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
