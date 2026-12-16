import Toybox.Lang;
import Toybox.Test;
import Toybox.Time;
import Toybox.Weather;

(:test)
function testCardinalWindDirections(logger as Test.Logger) as Boolean {
    Test.assertEqualMessage("N", WeatherModel.cardinalDirection(0), "0 deg is North");
    Test.assertEqualMessage("NE", WeatherModel.cardinalDirection(45), "45 deg is NE");
    Test.assertEqualMessage("E", WeatherModel.cardinalDirection(90), "90 deg is E");
    Test.assertEqualMessage("SW", WeatherModel.cardinalDirection(225), "225 deg is SW");
    Test.assertEqualMessage("SW", WeatherModel.cardinalDirection(-135), "-135 deg wraps to SW");
    Test.assertEqualMessage("N", WeatherModel.cardinalDirection(359), "359 deg wraps to N");
    return true;
}

(:test)
function testFormatHourTag(logger as Test.Logger) as Boolean {
    Test.assertEqualMessage("00h", WeatherModel.formatHourTag(24), "24 wraps to 00h");
    Test.assertEqualMessage("09h", WeatherModel.formatHourTag(9), "9 pads to 09h");
    Test.assertEqualMessage("21h", WeatherModel.formatHourTag(21), "21 formats to 21h");
    return true;
}

(:test)
function testConditionLabelsAndClamp(logger as Test.Logger) as Boolean {
    Test.assertEqualMessage("STORM", WeatherModel.conditionLabel(Weather.CONDITION_THUNDERSTORMS), "Thunderstorm label");
    Test.assertEqualMessage("CLR", WeatherModel.conditionLabel(Weather.CONDITION_CLEAR), "Clear label");
    Test.assertEqualMessage(0.0f, WeatherModel.clampFloat(-1.5f, 0.0f, 1.0f), "Clamp lower bound");
    Test.assertEqualMessage(1.0f, WeatherModel.clampFloat(2.5f, 0.0f, 1.0f), "Clamp upper bound");
    return true;
}

(:test)
function testThermalAndMipRgb222Validity(logger as Test.Logger) as Boolean {
    for (var tid = 0; tid <= 3; tid++) {
        var mip = new ThemePalette(tid, true);
        var cols = [
            mip.bg, mip.dialRing, mip.border, mip.textPrimary, mip.textSecondary,
            mip.accentPrimary, mip.accentSecondary, mip.accentAlert, mip.precipColor,
            mip.thermalColor(-5.0), mip.thermalColor(15.0), mip.thermalColor(30.0)
        ];
        for (var i = 0; i < cols.size(); i++) {
            var c = cols[i];
            var r = (c >> 16) & 0xFF;
            var g = (c >> 8) & 0xFF;
            var b = c & 0xFF;
            Test.assertMessage(r == 0x00 || r == 0x55 || r == 0xAA || r == 0xFF, "MIP R channel RGB222");
            Test.assertMessage(g == 0x00 || g == 0x55 || g == 0xAA || g == 0xFF, "MIP G channel RGB222");
            Test.assertMessage(b == 0x00 || b == 0x55 || b == 0xAA || b == 0xFF, "MIP B channel RGB222");
        }
    }
    return true;
}

(:test)
function testTelemetryFormatting(logger as Test.Logger) as Boolean {
    Test.assertEqualMessage("14°", TelemetryModel.formatTemp(14.2, 1), "Celsius rounding");
    Test.assertEqualMessage("-5°", TelemetryModel.formatTemp(-4.6, 1), "Negative Celsius rounding");
    Test.assertEqualMessage("50°", TelemetryModel.formatTemp(10.0, 2), "10C equals 50F");
    Test.assertEqualMessage("36", TelemetryModel.formatWindSpeed(10.0, 0), "10 m/s equals 36 km/h");
    Test.assertEqualMessage("12.4k", TelemetryModel.formatCompactSteps(12400), "Steps >= 10k compact");
    Test.assertEqualMessage("8420", TelemetryModel.formatCompactSteps(8420), "Steps < 10k exact");
    return true;
}

(:test)
function testWeatherModelNullSafeRefresh(logger as Test.Logger) as Boolean {
    var wm = new WeatherModel();
    wm.refresh(3, Time.now());
    Test.assertEqualMessage(4, wm.sectors.size(), "Always maintains 4 forecast sectors");
    Test.assertEqualMessage(3, wm.sectors[0].offsetHours, "First sector +3h");
    Test.assertEqualMessage(12, wm.sectors[3].offsetHours, "Fourth sector +12h");
    return true;
}

(:test)
function testEveryConditionHasAnIcon(logger as Test.Logger) as Boolean {
    // Garmin sends codes 0..53; only 53 (unknown) may fall back to the plain cloud.
    for (var c = 0; c < 53; c++) {
        Test.assertMessage(VectorIcons.kind(c) != 9, "condition " + c + " has no icon");
    }
    Test.assertEqualMessage(0, VectorIcons.kind(23), "mostly clear is clear");
    Test.assertEqualMessage(3, VectorIcons.kind(31), "drizzle is rain");
    Test.assertEqualMessage(3, VectorIcons.kind(49), "freezing rain shows rain");
    Test.assertEqualMessage(9, VectorIcons.kind(53), "unknown");
    return true;
}

(:test)
function testReadingConversions(logger as Test.Logger) as Boolean {
    Test.assertEqualMessage(12.0f, WeatherModel.toF(12, 0.0f), "Number to Float");
    Test.assertEqualMessage(7.5f, WeatherModel.toF(7.5d, 0.0f), "Double to Float");
    Test.assertEqualMessage(3.0f, WeatherModel.toF(null, 3.0f), "null falls back");
    Test.assertEqualMessage(45, WeatherModel.toN(45.6f, 0), "Float percent to Number");
    Test.assertEqualMessage(5, WeatherModel.toN("x", 5), "text falls back");
    Test.assertEqualMessage("W", WeatherModel.cardinalDirection(WeatherModel.toN(265.0f, 0)), "Float bearing");
    return true;
}

(:test)
function testBackupNormalizesOpenMeteo(logger as Test.Logger) as Boolean {
    var now = 1797386400;
    var data = {
        "current" => { "time" => now, "temperature_2m" => -1.3, "apparent_temperature" => -6.1, "weather_code" => 2,
                       "relative_humidity_2m" => 69, "wind_speed_10m" => 3.57, "wind_direction_10m" => 265 },
        "hourly" => { "time" => [now, now + 3600, now + 7200], "temperature_2m" => [-1.3, -1.8, -2.0],
                      "apparent_temperature" => [-6.0, -6.5, -7.0], "weather_code" => [2, 3, 61],
                      "precipitation_probability" => [0, 10, 60] },
        "daily" => { "time" => [now - 21600], "temperature_2m_max" => [0.6], "temperature_2m_min" => [-2.2],
                     "weather_code" => [3], "precipitation_probability_max" => [60] }
    };
    var clean = OnlineWx.normalize(data, [41.9, -87.6, now], now);
    Test.assertMessage(clean != null, "normalized");
    var cur = new OnlineNow(clean, now + 60);
    Test.assertEqualMessage(-1.3, cur.temperature, "current temperature");
    Test.assertEqualMessage(0.6, cur.highTemperature, "today's high from daily row");
    Test.assertEqualMessage(-2.2, cur.lowTemperature, "today's low from daily row");
    Test.assertEqualMessage(1, cur.condition, "Open-Meteo partly cloudy (2) mapped to Garmin partly cloudy (1)");
    return true;
}

(:test)
function testEveryFieldTypeComputes(logger as Test.Logger) as Boolean {
    var tel = new TelemetryModel();
    tel.refresh();
    var wx = new WeatherModel();
    var pal = new ThemePalette(0, true);
    var opts = new StratosRenderOpts();
    var fd = new FieldData();
    for (var t = 0; t < FieldData.COUNT; t++) {
        fd.compute(t, tel, wx, pal, opts);
        Test.assertMessage(fd.text != null && fd.text.length() > 0, "type " + t + " has text");
        Test.assertMessage(fd.ratio <= 1.0, "type " + t + " ratio in range");
    }
    return true;
}
