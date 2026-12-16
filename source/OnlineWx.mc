using Toybox.Activity;
using Toybox.Application;
using Toybox.Background;
using Toybox.Communications;
using Toybox.Lang;
using Toybox.Math;
using Toybox.PersistedContent;
using Toybox.Position;
using Toybox.System;
using Toybox.Time;
using Toybox.Weather;

// Open-Meteo backup weather (shared by the AZWatchFaces faces).
// Garmin's own weather reaches the watch only when Garmin Connect sends it. When it does not, a background request
// every 30 minutes, passed on by the paired phone, fetches 24 hours of forecast for the last known location
// (rounded to 0.1 degree). 48 hours are stored and used for up to 36, so the face stays filled through a day and a
// half without a successful request (phone away, or the phone app not passing requests on in the background).
// Where the watch is: a watch face cannot switch GPS on, and on a real watch the background service is rarely handed
// a position, so the FACE calls location() every minute and stores what it sees; the service reads the stored place.
// A watch with no Garmin weather and no recent GPS activity knows no place at all: the "Weather location" setting
// (WeatherPlace, typed as "latitude, longitude") covers that, and wins over the watch's own idea when it is filled in.
// (A city name was tried: the geocoding reply for a large city does not fit the 28 KB background memory.)
(:background)
module OnlineWx {
    const KEEP = 129600;
    // WeatherSource: 0 = Garmin weather with Open-Meteo backup (default), 1 = Garmin weather only.
    function enabled() {
        var v = Application.Properties.getValue("WeatherSource");
        // Some phone app versions hand a list setting back as text.
        if (v instanceof Lang.String) { v = v.toNumber(); }
        return v == null || v == 0;
    }
    function num(v) { return v instanceof Lang.Number || v instanceof Lang.Float || v instanceof Lang.Double || v instanceof Lang.Long; }
    function within(v, lo, hi) { return num(v) && v >= lo && v <= hi; }
    function val(v, lo, hi) { return within(v, lo, hi) ? v : null; }
    function round1(v) { return Math.round(v * 10.0) / 10.0; }
    function validPlace(p) { return p instanceof Lang.Array && p.size() == 3 && within(p[0], -90, 90) && within(p[1], -180, 180) && (p[0] != 0 || p[1] != 0) && num(p[2]); }
    // The wearer's own "latitude, longitude" for the backup, as [lat, lon, 0] rounded like any other place;
    // null while the setting is empty or is not two decimal numbers in range.
    function typed() {
        try {
            var v = Application.Properties.getValue("WeatherPlace");
            if (!(v instanceof Lang.String)) { return null; }
            var parts = ["", ""]; var k = 0;
            for (var i = 0; i < v.length(); i += 1) {
                var c = v.substring(i, i + 1);
                if (c.equals(",") || c.equals(";")) { k += 1; if (k > 1) { return null; } }
                else if ("0123456789.-+".find(c) != null) { parts[k] = parts[k] + c; }
                else if (!c.equals(" ")) { return null; }
            }
            if (k != 1 || parts[0].length() == 0 || parts[1].length() == 0) { return null; }
            var lat = parts[0].toFloat(); var lon = parts[1].toFloat();
            if (lat == null || lon == null) { return null; }
            var p = [round1(lat), round1(lon), 0];
            return validPlace(p) ? p : null;
        } catch (e) { return null; }
    }
    // True when something is typed into the setting at all (so a typing mistake can be named on the face).
    function typedAny() { var v = Application.Properties.getValue("WeatherPlace"); return v instanceof Lang.String && v.length() > 0; }
    function near(a, b) { return validPlace(a) && validPlace(b) && (a[0] - b[0]).abs() < 0.15 && (a[1] - b[1]).abs() < 0.15; }

    // The typed place if there is one. Otherwise the newest of: the stored place, Garmin's weather station, the
    // watch's last GPS fix. A position from an activity (kept by the watch for about an hour after it ends) is live,
    // so it wins. Called by the face and the service.
    function location() {
        var own = typed();
        if (own != null) { return own; }
        var now = Time.now().value();
        var old = Application.Storage.getValue("wxLoc");
        if (!validPlace(old)) { old = null; }
        var best = old;
        try {
            var w = Weather.getCurrentConditions();
            if (w != null && w.observationLocationPosition != null && w.observationTime != null) {
                var d = w.observationLocationPosition.toDegrees(); var t = w.observationTime.value();
                var c = [round1(d[0]), round1(d[1]), t];
                if (validPlace(c) && t <= now + 300 && (best == null || t > best[2])) { best = c; }
            }
        } catch (e) {}
        try {
            var p = Position.getInfo();
            if (p != null && p.position != null && p.when != null && p.accuracy != Position.QUALITY_NOT_AVAILABLE) {
                var d = p.position.toDegrees(); var t = p.when.value();
                var c = [round1(d[0]), round1(d[1]), t];
                if (validPlace(c) && t <= now + 300 && (best == null || t > best[2])) { best = c; }
            }
        } catch (e) {}
        try {
            var a = Activity.getActivityInfo();
            if (a != null && a.currentLocation != null) {
                var d = a.currentLocation.toDegrees();
                var c = [round1(d[0]), round1(d[1]), now];
                if (validPlace(c)) { best = c; }
            }
        } catch (e) {}
        // Stored when the place moves, or every six hours to keep its age honest (not every minute: flash wear).
        if (best != null && (old == null || old[0] != best[0] || old[1] != best[1] || best[2] - old[2] > 21600)) {
            Application.Storage.setValue("wxLoc", best);
        }
        return best;
    }

    // Open-Meteo WMO weather code to Garmin Weather.CONDITION_*.
    function condition(code) {
        if (!num(code)) { return 53; }
        if (code == 0) { return 0; } if (code == 1) { return 23; } if (code == 2) { return 1; } if (code == 3) { return 20; }
        if (code == 45 || code == 48) { return 8; }
        if (code == 51 || code == 53 || code == 55) { return 31; }
        if (code == 56 || code == 57 || code == 66 || code == 67) { return 49; }
        if (code == 61 || code == 63 || code == 65) { return 3; }
        if (code == 71 || code == 73 || code == 75 || code == 77 || code == 85 || code == 86) { return 4; }
        if (code == 80 || code == 81 || code == 82) { return 11; }
        if (code == 95 || code == 96 || code == 99) { return 6; }
        return 53;
    }
    function at(d, k, i) {
        if (!(d instanceof Lang.Dictionary)) { return null; }
        var a = d[k];
        if (!(a instanceof Lang.Array) || i >= a.size()) { return null; }
        return a[i];
    }

    // Stored form: c = [time, temp, feels, condition, humidity, wind m/s, wind bearing],
    // h = [[time, temp, condition, rain %, feels]] (up to 24), d = [[local midnight, high, low, condition, rain %]] (3).
    // Open-Meteo stamps rain for the hour that ENDS at the stamp (precipitation_probability and the rain part of
    // weather_code are "preceding hour" values), while the faces, like Garmin, read a row as the hour that starts at
    // its stamp. So the rain chance and condition for row i are taken from row i + 1, and 49 hours are requested.
    function normalize(data, place, now) {
        if (!validPlace(place) || !(data instanceof Lang.Dictionary)) { return null; }
        var c = data["current"]; var h = data["hourly"]; var d = data["daily"];
        if (!(c instanceof Lang.Dictionary) || !within(c["time"], now - 7200, now + 900) || !within(c["temperature_2m"], -100, 70)) { return null; }
        var out = { "fetched" => now, "loc" => place,
            "c" => [c["time"], c["temperature_2m"], val(c["apparent_temperature"], -150, 100), condition(c["weather_code"]),
                    val(c["relative_humidity_2m"], 0, 100), val(c["wind_speed_10m"], 0, 150), val(c["wind_direction_10m"], 0, 360)],
            "h" => [], "d" => [] };
        for (var i = 0; i < 48; i += 1) {
            var t = at(h, "time", i); var temp = at(h, "temperature_2m", i);
            if (within(t, now - 3600, now + 172800) && within(temp, -100, 70)) {
                out["h"].add([t, temp, condition(at(h, "weather_code", i + 1)), val(at(h, "precipitation_probability", i + 1), 0, 100),
                              val(at(h, "apparent_temperature", i), -150, 100)]);
            }
        }
        for (var i = 0; i < 3; i += 1) {
            var t = at(d, "time", i); var hi = at(d, "temperature_2m_max", i); var lo = at(d, "temperature_2m_min", i);
            if (within(t, now - 172800, now + 432000) && within(hi, -100, 70) && within(lo, -100, 70)) {
                out["d"].add([t, hi, lo, condition(at(d, "weather_code", i)), val(at(d, "precipitation_probability_max", i), 0, 100)]);
            }
        }
        return out["h"].size() == 0 ? null : out;
    }

    // The stored forecast, if it is under 36 hours old.
    function cache(now) {
        var c = Application.Storage.getValue("wxOnline");
        if (c instanceof Lang.Dictionary && c["c"] instanceof Lang.Array && c["c"].size() == 7 && c["h"] instanceof Lang.Array
            && c["d"] instanceof Lang.Array && validPlace(c["loc"]) && within(c["fetched"], now - KEEP, now + 300)) { return c; }
        return null;
    }
}

(:background)
class OnlineWxService extends System.ServiceDelegate {
    var place;
    function initialize() { ServiceDelegate.initialize(); }
    // Status strings are shown on the face when there is no weather at all, so they are written for the wearer.
    function done(status) { Application.Storage.setValue("wxStatus", status); Background.exit(status); }
    function onTemporalEvent() {
        if (!OnlineWx.enabled()) { Background.exit(null); return; }
        place = OnlineWx.location();
        // No place: the wearer can type one (setting "Weather location"), or has typed one that cannot be read.
        if (place == null) { done(OnlineWx.typedAny() ? "BAD WEATHER LOCATION" : "SET WEATHER LOCATION"); return; }
        var now = Time.now().value(); var old = OnlineWx.cache(now);
        // Wakes every five minutes; fetches at most every 30 minutes unless the place has changed.
        if (old != null && now - old["fetched"] < 1800 && OnlineWx.near(old["loc"], place)) { Background.exit(null); return; }
        if (!System.getDeviceSettings().phoneConnected) { done("CONNECT PHONE TO SYNC"); return; }
        var params = { "latitude" => place[0].format("%.1f"), "longitude" => place[1].format("%.1f"),
            "current" => "temperature_2m,apparent_temperature,weather_code,relative_humidity_2m,wind_speed_10m,wind_direction_10m",
            "hourly" => "temperature_2m,apparent_temperature,weather_code,precipitation_probability",
            "daily" => "temperature_2m_max,temperature_2m_min,weather_code,precipitation_probability_max",
            "forecast_hours" => 49, "forecast_days" => 3, "timezone" => "auto", "timeformat" => "unixtime", "wind_speed_unit" => "ms" };
        try {
            Communications.makeWebRequest("https://api.open-meteo.com/v1/forecast", params,
                { :method => Communications.HTTP_REQUEST_METHOD_GET, :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON },
                method(:onResponse));
        } catch (e) { done("WEATHER ERROR 0"); }
    }
    function onResponse(code as Lang.Number, data as Null or Lang.Dictionary or Lang.String or PersistedContent.Iterator) as Void {
        // A failed request: the phone link (-104 no phone, -2 timed out), or the service's own answer with its code.
        if (code != 200) { done(code == -104 || code == -2 ? "CONNECT PHONE TO SYNC" : "WEATHER ERROR " + code); return; }
        var clean = null;
        try { clean = OnlineWx.normalize(data, place, Time.now().value()); } catch (e) { clean = null; }
        data = null;
        if (clean == null) { done("WEATHER ERROR 1"); return; }
        Application.Storage.setValue("wxOnline", clean);
        done("OK");
    }
}

// Foreground stand-ins with the same fields as Garmin's Weather classes, so each face reads them the same way.
class OnlineNow {
    var temperature; var feelsLikeTemperature; var condition; var observationTime; var observationLocationPosition;
    var observationLocationName = "OPEN-METEO";
    var relativeHumidity; var windSpeed; var windBearing; var precipitationChance = null;
    var highTemperature = null; var lowTemperature = null;
    var fetched;                           // when the forecast was downloaded
    var estimated = false;                 // true once a forecast hour stands in for the observation
    function initialize(cache, now) {
        var c = cache["c"]; var t = c[0]; fetched = cache["fetched"];
        temperature = c[1]; feelsLikeTemperature = c[2]; condition = c[3]; relativeHumidity = c[4]; windSpeed = c[5]; windBearing = c[6];
        var rows = cache["h"];
        for (var i = 0; i < rows.size(); i += 1) {
            var r = rows[i];
            if (r[0] <= now && now < r[0] + 3600) {
                precipitationChance = r[3];
                // Over 90 minutes after the observation, the forecast hour covering now stands in for it.
                if (now - t > 5400) {
                    temperature = r[1]; feelsLikeTemperature = r[4] == null ? r[1] : r[4]; condition = r[2];
                    relativeHumidity = null; windSpeed = null; windBearing = null; t = r[0]; estimated = true;
                }
                break;
            }
        }
        observationTime = new Time.Moment(t);
        var loc = cache["loc"];
        observationLocationPosition = new Position.Location({ :latitude => loc[0], :longitude => loc[1], :format => :degrees });
        var day = OnlineUse.today(cache, now);
        if (day != null) { highTemperature = day[1]; lowTemperature = day[2]; }
    }
}

class OnlineHour {
    var forecastTime; var temperature; var condition; var precipitationChance; var feelsLikeTemperature;
    var relativeHumidity = null; var windSpeed = null; var windBearing = null;
    function initialize(r) {
        forecastTime = new Time.Moment(r[0]); temperature = r[1]; condition = r[2]; precipitationChance = r[3];
        feelsLikeTemperature = r.size() > 4 ? r[4] : null;
    }
}

class OnlineDay {
    var forecastTime; var highTemperature; var lowTemperature; var condition; var precipitationChance;
    function initialize(r) { forecastTime = new Time.Moment(r[0]); highTemperature = r[1]; lowTemperature = r[2]; condition = r[3]; precipitationChance = r[4]; }
}

module OnlineUse {
    // Hours from the one covering now onward, as forecast objects.
    function hours(cache, now) {
        var out = []; var rows = cache["h"];
        for (var i = 0; i < rows.size(); i += 1) { if (rows[i][0] + 3600 > now) { out.add(new OnlineHour(rows[i])); } }
        return out;
    }
    // Days from today onward (daily rows start at local midnight).
    function days(cache, now) {
        var out = []; var rows = cache["d"];
        for (var i = 0; i < rows.size(); i += 1) { if (rows[i][0] + 86400 > now) { out.add(new OnlineDay(rows[i])); } }
        return out;
    }
    function today(cache, now) {
        var rows = cache["d"];
        for (var i = 0; i < rows.size(); i += 1) { if (rows[i][0] <= now && now < rows[i][0] + 86400) { return rows[i]; } }
        return null;
    }
    // Why there is no weather at all, for the face to show: the backup is switched off, or its last word.
    function status() {
        if (!OnlineWx.enabled()) { return "WEATHER BACKUP IS OFF"; }
        var s = Application.Storage.getValue("wxStatus");
        return (s instanceof Lang.String && !s.equals("OK")) ? s : null;
    }
    var kicked = 0;
    // The background service should wake every five minutes. If its event is no longer registered, or it has not run
    // for 20 minutes, the face registers it again (at most once in ten minutes). Called by the face every minute.
    function keepAlive(now) {
        if (now - kicked < 600 || !OnlineWx.enabled()) { return; }
        try {
            var last = Background.getLastTemporalEventTime();
            if (Background.getTemporalEventRegisteredTime() == null || (last != null && now - last.value() > 1200)) {
                kicked = now;
                Background.registerForTemporalEvent(new Time.Duration(300));
            }
        } catch (e) {}
    }
    // Hours since the forecast was downloaded, for a stand-in reading; 0 for Garmin's own weather.
    function age(current, now) {
        if (current instanceof OnlineNow && current.fetched != null) { return ((now - current.fetched) / 3600).toNumber(); }
        return 0;
    }
}
