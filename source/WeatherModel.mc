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

    //! Refreshes weather state from Toybox.Weather using the requested sector step (2h or 3h).
    function refresh(stepHours as Number, nowMoment as Time.Moment) as Void {
        hasData = false;
        nextAlertLabel = "";
        nextAlertSectorIdx = -1;

        var step = (stepHours == 2) ? 2 : 3;
        for (var i = 0; i < 4; i++) {
            sectors[i].reset((i + 1) * step);
        }

        var current = Weather.getCurrentConditions();
        if (current != null) {
            if (current.temperature != null) {
                currentTempC = (current.temperature as Numeric).toFloat();
                hasData = true;
            }
            feelsLikeC = (current has :feelsLikeTemperature && current.feelsLikeTemperature != null)
                ? (current.feelsLikeTemperature as Numeric).toFloat()
                : currentTempC;
            highTempC = (current.highTemperature != null)
                ? (current.highTemperature as Numeric).toFloat()
                : currentTempC;
            lowTempC = (current.lowTemperature != null)
                ? (current.lowTemperature as Numeric).toFloat()
                : currentTempC;
            condition = (current.condition != null)
                ? (current.condition as Number)
                : Weather.CONDITION_UNKNOWN;
            precipChance = (current.precipitationChance != null)
                ? (current.precipitationChance as Number)
                : 0;
            humidity = (current.relativeHumidity != null)
                ? (current.relativeHumidity as Number)
                : 0;
            uvIndex = (current has :uvIndex && current.uvIndex != null)
                ? (current.uvIndex as Numeric).toFloat()
                : 0.0;

            if (current.windSpeed != null) {
                windSpeedMs = (current.windSpeed as Numeric).toFloat();
                windBearingDeg = (current.windBearing != null)
                    ? (current.windBearing as Number)
                    : 0;
                hasWind = true;
            } else {
                hasWind = false;
            }

            computeSolarWindow(current.observationLocationPosition, nowMoment);
        } else {
            computeSolarWindow(null, nowMoment);
        }

        var hourly = Weather.getHourlyForecast();
        if (hourly != null && hourly.size() > 0) {
            populateForecastSectors(hourly, nowMoment, step);
        }
    }

    private function computeSolarWindow(loc as Position.Location?, nowMoment as Time.Moment) as Void {
        var nowInfo = Gregorian.info(nowMoment, Time.FORMAT_SHORT);
        var nowHourF = nowInfo.hour.toFloat() + (nowInfo.min.toFloat() / 60.0);

        sunriseHour = 6.5;
        sunsetHour = 18.5;

        if (loc != null) {
            var sr = Weather.getSunrise(loc, nowMoment);
            var ss = Weather.getSunset(loc, nowMoment);
            if (sr != null && ss != null) {
                var srInfo = Gregorian.info(sr as Time.Moment, Time.FORMAT_SHORT);
                var ssInfo = Gregorian.info(ss as Time.Moment, Time.FORMAT_SHORT);
                sunriseHour = srInfo.hour.toFloat() + (srInfo.min.toFloat() / 60.0);
                sunsetHour = ssInfo.hour.toFloat() + (ssInfo.min.toFloat() / 60.0);
            }
        }

        if (sunsetHour <= sunriseHour + 0.5) {
            sunriseHour = 6.5;
            sunsetHour = 18.5;
        }

        isDaylight = (nowHourF >= sunriseHour && nowHourF <= sunsetHour);
        if (isDaylight) {
            solarProgress = clampFloat((nowHourF - sunriseHour) / (sunsetHour - sunriseHour), 0.0, 1.0);
        } else {
            var nightLen = 24.0 - (sunsetHour - sunriseHour);
            var elapsed = (nowHourF > sunsetHour) ? (nowHourF - sunsetHour) : ((24.0 - sunsetHour) + nowHourF);
            solarProgress = clampFloat(elapsed / nightLen, 0.0, 1.0);
        }
    }

    private function populateForecastSectors(
        hourly as Array<Weather.HourlyForecast>,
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
                    var fInfo = Gregorian.info(best.forecastTime as Time.Moment, Time.FORMAT_SHORT);
                    sec.hour24 = fInfo.hour;
                }
                sec.tempC = (best.temperature != null)
                    ? (best.temperature as Numeric).toFloat()
                    : currentTempC;
                sec.precipChance = (best.precipitationChance != null)
                    ? (best.precipitationChance as Number)
                    : 0;
                sec.condition = (best.condition != null)
                    ? (best.condition as Number)
                    : condition;
                sec.valid = true;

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
        hourly as Array<Weather.HourlyForecast>,
        targetSec as Number,
        fallbackIdx as Number
    ) as Weather.HourlyForecast? {
        var bestItem = null as Weather.HourlyForecast?;
        var bestDiff = 9999999;

        for (var j = 0; j < hourly.size(); j++) {
            var item = hourly[j];
            if (item != null && item.forecastTime != null) {
                var diff = ((item.forecastTime as Time.Moment).value() - targetSec).abs();
                if (diff < bestDiff) {
                    bestDiff = diff;
                    bestItem = item;
                }
            }
        }

        if (bestItem == null && fallbackIdx >= 0 && fallbackIdx < hourly.size()) {
            bestItem = hourly[fallbackIdx];
        }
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
            default: return "SYNC";
        }
    }

    static function clampFloat(v as Float, lo as Float, hi as Float) as Float {
        if (v < lo) { return lo; }
        if (v > hi) { return hi; }
        return v;
    }
}
