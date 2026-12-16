import Toybox.Lang;
import Toybox.Math;
import Toybox.Position;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.Weather;

//! Represents one future forecast slot inside the 4-sector retrograde meteo-fan.
class ForecastSector {
    public var offsetHours as Number = 3;
    public var hour24 as Number = 0;
    public var tempC as Float = 0.0;
    public var precipChance as Number = 0;
    public var condition as Number = Weather.CONDITION_UNKNOWN;
    public var valid as Boolean = false;

    function initialize(offH as Number) {
        offsetHours = offH;
    }

    function reset(offH as Number) as Void {
        offsetHours = offH;
        hour24 = 0;
        tempC = 0.0;
        precipChance = 0;
        condition = Weather.CONDITION_UNKNOWN;
        valid = false;
    }
}

//! Aggregates current weather, wind vector, solar progress, and 4 advance forecast sectors.
class WeatherModel {
    public var hasData as Boolean = false;
    public var currentTempC as Float = 0.0;
    public var feelsLikeC as Float = 0.0;
    public var highTempC as Float = 0.0;
    public var lowTempC as Float = 0.0;
    public var condition as Number = Weather.CONDITION_UNKNOWN;
    public var precipChance as Number = 0;
    public var windSpeedMs as Float = 0.0;
    public var windBearingDeg as Number = 0;
    public var hasWind as Boolean = false;
    public var uvIndex as Float = 0.0;
    public var humidity as Number = 0;

    public var isDaylight as Boolean = true;
    public var sunriseHour as Float = 6.5;
    //! True when sunrise / sunset come from a real location (false = 06:30 / 18:30 guess).
    public var solarKnown as Boolean = false;
    //! 0 normal, 1 polar day (sun never sets), 2 polar night (sun never rises).
    public var polar as Number = 0;
    //! Local time of the last refresh, in hours.
    public var nowHour as Float = 12.0;
    public var sunsetHour as Float = 18.5;
    public var solarProgress as Float = 0.5;

    public var sectors as Array<ForecastSector>;
    public var nextAlertLabel as String = "";
    public var nextAlertSectorIdx as Number = -1;

    function initialize() {
        sectors = [
            new ForecastSector(3),
            new ForecastSector(6),
            new ForecastSector(9),
            new ForecastSector(12)
        ];
    }

    //! True when the readings come from the Open-Meteo backup instead of Garmin weather.
    public var isBackup as Boolean = false;
    //! Short reason for missing weather, for the face to show (null when weather is shown).
    public var statusText as String? = null;
    //! Test hook: pretend Garmin's weather is missing (the owner's fenix 6 gets none).
    public var noGarmin as Boolean = false;

    //! Refreshes weather state: Garmin weather when fresh, otherwise the stored Open-Meteo forecast.
    function refresh(stepHours as Number, nowMoment as Time.Moment) as Void {
        hasData = false;
        hasWind = false;
        isBackup = false;
        statusText = null;
        nextAlertLabel = "";
        nextAlertSectorIdx = -1;

        var step = (stepHours == 2) ? 2 : 3;
        var nowHour = Gregorian.info(nowMoment, Time.FORMAT_SHORT).hour;
        for (var i = 0; i < 4; i++) {
            sectors[i].reset((i + 1) * step);
            // Hour tags stay right even before any forecast has arrived.
            sectors[i].hour24 = (nowHour + (i + 1) * step) % 24;
        }

        var now = nowMoment.value();
        OnlineUse.keepAlive(now);
        var current = null;
        var hourly = null;
        if (!noGarmin) {
            try { current = Weather.getCurrentConditions(); } catch (e) { current = null; }
            try { hourly = Weather.getHourlyForecast(); } catch (e) { hourly = null; }
        }
        // Garmin weather counts when it is under 3 hours old and has a temperature.
        var garminFresh = current != null && current.temperature != null && current.observationTime != null
            && now - current.observationTime.value() <= 10800;
        if ((!garminFresh || hourly == null || hourly.size() == 0) && OnlineWx.enabled()) {
            // The background service is rarely handed a position on a real watch, so the face stores it for it.
            OnlineWx.location();
            var cache = OnlineWx.cache(now);
            if (cache != null) {
                current = new OnlineNow(cache, now);
                hourly = OnlineUse.hours(cache, now);
                isBackup = true;
            }
        }

        if (current != null && current.temperature != null) {
            currentTempC = toF(current.temperature, 0.0);
            hasData = true;
            feelsLikeC = toF(current.feelsLikeTemperature, currentTempC);
            highTempC = toF(current.highTemperature, currentTempC);
            lowTempC = toF(current.lowTemperature, currentTempC);
            condition = toN(current.condition, Weather.CONDITION_UNKNOWN);
            precipChance = toN(current.precipitationChance, 0);
            humidity = toN(current.relativeHumidity, 0);
            if (current.windSpeed != null) {
                windSpeedMs = toF(current.windSpeed, 0.0);
                windBearingDeg = toN(current.windBearing, 0);
                hasWind = true;
            }
            var pos = null;
            try { pos = current.observationLocationPosition; } catch (e) { pos = null; }
            computeSolarWindow(pos, nowMoment);
        } else {
            computeSolarWindow(null, nowMoment);
            statusText = OnlineUse.status();
            if (statusText == null) { statusText = OnlineWx.enabled() ? "WEATHER SYNCING" : "NO WEATHER"; }
        }

        if (hasData && hourly != null && hourly.size() > 0) {
            populateForecastSectors(hourly, nowMoment, step);
        }
    }

    //! Any numeric reading (Number, Float, Double, Long, or a String a phone app handed back) to Float.
    static function toF(v, fallback as Float) as Float {
        if (v == null) { return fallback; }
        if (v instanceof Lang.Number || v instanceof Lang.Float || v instanceof Lang.Double || v instanceof Lang.Long) { return v.toFloat(); }
        return fallback;
    }

    static function toN(v, fallback as Number) as Number {
        if (v == null) { return fallback; }
        if (v instanceof Lang.Number) { return v; }
        if (v instanceof Lang.Float || v instanceof Lang.Double || v instanceof Lang.Long) { return v.toNumber(); }
        return fallback;
    }

    private function computeSolarWindow(loc as Position.Location?, nowMoment as Time.Moment) as Void {
        var nowInfo = Gregorian.info(nowMoment, Time.FORMAT_SHORT);
        var nowHourF = nowInfo.hour.toFloat() + (nowInfo.min.toFloat() / 60.0);

        sunriseHour = 6.5;
        sunsetHour = 18.5;
        solarKnown = false;
        polar = 0;
        nowHour = nowHourF;

        if (loc == null) {
            // Garmin weather carries no station position on some watches: use the place the backup knows.
            var p = OnlineWx.location();
            if (p != null) {
                loc = new Position.Location({ :latitude => p[0], :longitude => p[1], :format => :degrees });
            }
        }
        if (loc != null && (Weather has :getSunrise)) {
            var sr = Weather.getSunrise(loc, nowMoment);
            var ss = Weather.getSunset(loc, nowMoment);
            if (sr != null && ss != null) {
                var srInfo = Gregorian.info(sr as Time.Moment, Time.FORMAT_SHORT);
                var ssInfo = Gregorian.info(ss as Time.Moment, Time.FORMAT_SHORT);
                sunriseHour = srInfo.hour.toFloat() + (srInfo.min.toFloat() / 60.0);
                sunsetHour = ssInfo.hour.toFloat() + (ssInfo.min.toFloat() / 60.0);
                solarKnown = true;
            } else {
                // No sunrise or sunset today: polar day or polar night, from latitude x solar declination.
                var doy = (nowMoment.value() / 86400) % 365;
                var decl = 23.44 * Math.sin(2.0 * Math.PI * (doy - 81).toFloat() / 365.0);
                var lat = loc.toDegrees()[0];
                polar = (lat * decl > 0) ? 1 : 2;
                solarKnown = true;
            }
        }

        if (sunsetHour <= sunriseHour + 0.5) {
            sunriseHour = 6.5;
            sunsetHour = 18.5;
            if (polar == 0) { solarKnown = false; }
        }

        isDaylight = (polar == 1) || (polar == 0 && nowHourF >= sunriseHour && nowHourF <= sunsetHour);
        if (isDaylight) {
            solarProgress = clampFloat((nowHourF - sunriseHour) / (sunsetHour - sunriseHour), 0.0, 1.0);
        } else {
            var nightLen = 24.0 - (sunsetHour - sunriseHour);
            var elapsed = (nowHourF > sunsetHour) ? (nowHourF - sunsetHour) : ((24.0 - sunsetHour) + nowHourF);
            solarProgress = clampFloat(elapsed / nightLen, 0.0, 1.0);
        }
    }

    private function populateForecastSectors(
        hourly as Array,
        nowMoment as Time.Moment,
        stepHours as Number
    ) as Void {
        var nowSec = nowMoment.value();
        var nowInfo = Gregorian.info(nowMoment, Time.FORMAT_SHORT);
        var highestPrecip = 0;

        for (var i = 0; i < 4; i++) {
            var targetOffsetH = (i + 1) * stepHours;
            var targetSec = nowSec + (targetOffsetH * 3600);
            var best = findClosestHourly(hourly, targetSec, targetOffsetH - 1);

            var sec = sectors[i];
            sec.hour24 = (nowInfo.hour + targetOffsetH) % 24;

            if (best != null) {
                if (best.forecastTime != null) {
                    var fInfo = Gregorian.info(best.forecastTime, Time.FORMAT_SHORT);
                    sec.hour24 = fInfo.hour;
                }
                sec.tempC = toF(best.temperature, currentTempC);
                sec.precipChance = toN(best.precipitationChance, 0);
                sec.condition = toN(best.condition, condition);
                sec.valid = (best.temperature != null);

                if (sec.precipChance > highestPrecip && sec.precipChance >= 45) {
                    highestPrecip = sec.precipChance;
                    nextAlertSectorIdx = i;
                    var tag = (sec.condition == Weather.CONDITION_THUNDERSTORMS || sec.condition == Weather.CONDITION_SCATTERED_THUNDERSTORMS) ? "STM " : "";
                    nextAlertLabel = tag + formatHourTag(sec.hour24) + " " + sec.precipChance.toString() + "%";
                }
            }
        }
    }

    private function findClosestHourly(
        hourly as Array,
        targetSec as Number,
        fallbackIdx as Number
    ) {
        var bestItem = null;
        var bestDiff = 9999999;

        for (var j = 0; j < hourly.size(); j++) {
            var item = hourly[j];
            if (item != null && item.forecastTime != null) {
                var diff = (item.forecastTime.value() - targetSec).abs();
                if (diff < bestDiff) {
                    bestDiff = diff;
                    bestItem = item;
                }
            }
        }

        // A forecast hour more than 90 minutes from the target belongs to another slot: leave the sector empty.
        if (bestDiff > 5400) { return null; }
        return bestItem;
    }

    static function formatHourTag(hour24 as Number) as String {
        var h = hour24 % 24;
        if (h < 0) { h += 24; }
        return h.format("%02d") + "h";
    }

    static function cardinalDirection(deg as Number) as String {
        var dirs = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"];
        var norm = ((deg % 360) + 360) % 360;
        var idx = (((norm + 22.5) / 45.0).toNumber()) % 8;
        return dirs[idx];
    }

    static function conditionLabel(cond as Number) as String {
        switch (cond) {
            case Weather.CONDITION_CLEAR: return "CLR";
            case Weather.CONDITION_PARTLY_CLOUDY: return "P CLD";
            case Weather.CONDITION_MOSTLY_CLOUDY: return "M CLD";
            case Weather.CONDITION_CLOUDY: return "CLDY";
            case Weather.CONDITION_RAIN: return "RAIN";
            case Weather.CONDITION_LIGHT_RAIN: return "LT RN";
            case Weather.CONDITION_HEAVY_RAIN: return "HVY RN";
            case Weather.CONDITION_SCATTERED_SHOWERS: return "SHWR";
            case Weather.CONDITION_THUNDERSTORMS:
            case Weather.CONDITION_SCATTERED_THUNDERSTORMS: return "STORM";
            case Weather.CONDITION_SNOW:
            case Weather.CONDITION_LIGHT_SNOW:
            case Weather.CONDITION_HEAVY_SNOW: return "SNOW";
            case Weather.CONDITION_WINTRY_MIX:
            case Weather.CONDITION_LIGHT_RAIN_SNOW:
            case Weather.CONDITION_HEAVY_RAIN_SNOW: return "SLEET";
            case Weather.CONDITION_FOG:
            case Weather.CONDITION_HAZY: return "FOG";
            case Weather.CONDITION_WINDY: return "WINDY";
            case Weather.CONDITION_HAIL: return "HAIL";
            default: return "";
        }
    }

    static function clampFloat(v as Float, lo as Float, hi as Float) as Float {
        if (v < lo) { return lo; }
        if (v > hi) { return hi; }
        return v;
    }
}
