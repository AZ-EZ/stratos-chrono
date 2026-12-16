import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;

//! What one configurable field shows. Type ids match the settings lists (tools/make_settings.py).
//!  0 Off, 1 Heart rate, 2 Steps, 3 Distance, 4 Calories, 5 Floors, 6 Intensity minutes (week), 7 Body Battery,
//!  8 Stress, 9 Pulse Ox, 10 Respiration, 11 Recovery time, 12 Barometer, 13 Altitude, 14 Watch battery,
//!  15 Battery days, 16 Notifications, 17 Phone connection, 18 Alarms, 19 High / low, 20 Feels like, 21 Wind,
//!  22 Humidity, 23 Chance of rain, 24 Next sunrise / sunset, 25 Watch temperature, 26 Active minutes today, 27 UV index
class FieldData {
    public var text as String = "";
    public var ratio as Float = -1.0;      // 0..1 for arc slots; -1 = no gauge
    public var state as Number = -1;       // state colour for glyph / value when the colour setting is Auto (-1 = neutral)
    public var extra as Numeric = 0;       // passed to the glyph (hPa, wind bearing, battery %, phone on)
    public var trend as Number = 99;       // barometer trend (-2..1); 99 = none

    static const COUNT = 28;

    function compute(type as Number, tel as TelemetryModel, wx as WeatherModel, pal as ThemePalette, opts as StratosRenderOpts) as Void {
        text = "--";
        ratio = -1.0;
        state = -1;
        extra = 0;
        trend = 99;
        var ds = System.getDeviceSettings();
        switch (type) {
            case 1:
                if (tel.heartRate > 0) { text = tel.heartRate.toString(); }
                state = (tel.hrZone >= 4) ? pal.accentAlert : ((tel.hrZone == 3) ? pal.accentSecondary : -1);
                break;
            case 2:
                text = TelemetryModel.formatCompactSteps(tel.steps);
                ratio = tel.stepRatio;
                if (tel.stepRatio >= 1.0) { state = pal.accentGood; }
                break;
            case 3:
                if (tel.distanceCm >= 0) {
                    var km = tel.distanceCm.toFloat() / 100000.0;
                    var v = (ds.distanceUnits == System.UNIT_STATUTE) ? km / 1.609344 : km;
                    text = v.format((v >= 100.0) ? "%.0f" : "%.1f");
                }
                break;
            case 4:
                if (tel.calories >= 0) { text = tel.calories.toString(); }
                break;
            case 5:
                if (tel.floors >= 0) {
                    text = tel.floors.toString();
                    ratio = clamp(tel.floors.toFloat() / tel.floorsGoal.toFloat());
                    if (tel.floors >= tel.floorsGoal) { state = pal.accentGood; }
                }
                break;
            case 6:
                if (tel.intensityWeek >= 0) {
                    text = tel.intensityWeek.toString();
                    ratio = clamp(tel.intensityWeek.toFloat() / tel.intensityGoal.toFloat());
                    if (tel.intensityWeek >= tel.intensityGoal) { state = pal.accentGood; }
                }
                break;
            case 7:
                if (tel.bodyBattery >= 0) {
                    text = tel.bodyBattery.toString();
                    ratio = clamp(tel.bodyBattery.toFloat() / 100.0);
                }
                break;
            case 8:
                if (tel.stress >= 0) {
                    text = tel.stress.toString();
                    ratio = clamp(tel.stress.toFloat() / 100.0);
                    if (tel.stress >= 76) { state = pal.accentAlert; } else if (tel.stress >= 51) { state = pal.accentSecondary; }
                }
                break;
            case 9:
                if (tel.spo2 > 0) {
                    text = tel.spo2.toString() + "%";
                    ratio = clamp(tel.spo2.toFloat() / 100.0);
                    if (tel.spo2 < 90) { state = pal.accentAlert; }
                }
                break;
            case 10:
                if (tel.respiration > 0) { text = tel.respiration.toString(); }
                break;
            case 11:
                if (tel.recoveryHours >= 0) { text = tel.recoveryHours.toString() + "h"; }
                break;
            case 12:
                extra = tel.pressureValid ? tel.pressureHpa : 1013.0;
                if (tel.pressureValid) {
                    text = Math.round(tel.pressureHpa).toNumber().toString();
                    trend = 0;
                    if (tel.stormDropAlert) { trend = -2; } else if (tel.pressureDelta6h <= -1.2) { trend = -1; } else if (tel.pressureDelta6h >= 1.2) { trend = 1; }
                }
                if (tel.stormDropAlert) { state = pal.accentAlert; }
                break;
            case 13:
                if (tel.altitudeM != null) {
                    var m = tel.altitudeM as Float;
                    var v = (ds.elevationUnits == System.UNIT_STATUTE) ? m * 3.28084 : m;
                    text = Math.round(v).toNumber().toString();
                }
                break;
            case 14:
                extra = tel.batteryPct;
                text = tel.batteryPct.toString() + "%";
                ratio = clamp(tel.batteryPct.toFloat() / 100.0);
                state = (tel.batteryPct <= 15) ? pal.accentAlert : ((tel.batteryPct <= 30) ? pal.accentSecondary : -1);
                break;
            case 15:
                extra = tel.batteryPct;
                if (tel.batteryDays > 0.0) { text = Math.round(tel.batteryDays).toNumber().toString() + "d"; }
                ratio = clamp(tel.batteryPct.toFloat() / 100.0);
                state = (tel.batteryPct <= 15) ? pal.accentAlert : ((tel.batteryPct <= 30) ? pal.accentSecondary : -1);
                break;
            case 16:
                text = tel.notifications.toString();
                if (tel.notifications > 0) { state = pal.accentPrimary; }
                break;
            case 17:
                extra = tel.phoneConnected ? 1 : 0;
                text = tel.phoneConnected ? "ON" : "OFF";
                break;
            case 18:
                text = tel.alarms.toString();
                break;
            case 19:
                if (wx.hasData) {
                    text = TelemetryModel.formatTemp(wx.highTempC, opts.tempUnitMode) + "/" + TelemetryModel.formatTemp(wx.lowTempC, opts.tempUnitMode);
                }
                break;
            case 20:
                if (wx.hasData) { text = TelemetryModel.formatTemp(wx.feelsLikeC, opts.tempUnitMode); }
                break;
            case 21:
                if (wx.hasData && wx.hasWind) {
                    text = TelemetryModel.formatWindSpeed(wx.windSpeedMs, opts.windUnitMode);
                    extra = wx.windBearingDeg;
                }
                break;
            case 22:
                if (wx.hasData && wx.humidity > 0) {
                    text = wx.humidity.toString() + "%";
                    ratio = clamp(wx.humidity.toFloat() / 100.0);
                }
                break;
            case 23:
                if (wx.hasData) {
                    text = wx.precipChance.toString() + "%";
                    ratio = clamp(wx.precipChance.toFloat() / 100.0);
                    if (wx.precipChance >= 50) { state = pal.precipColor; }
                }
                break;
            case 24:
                text = nextSunEvent(wx, opts.is24Hour);
                break;
            case 25:
                if (tel.deviceTempC != null) { text = TelemetryModel.formatTemp(tel.deviceTempC as Float, opts.tempUnitMode); }
                break;
            case 26:
                if (tel.activeToday >= 0) { text = tel.activeToday.toString(); }
                break;
            case 27:
                if (wx.hasData && wx.uvIndex > 0.0) {
                    text = Math.round(wx.uvIndex).toNumber().toString();
                    if (wx.uvIndex >= 6.0) { state = pal.accentSecondary; }
                    if (wx.uvIndex >= 8.0) { state = pal.accentAlert; }
                } else if (wx.hasData) {
                    text = "0";
                }
                break;
        }
    }

    static function clamp(v as Float) as Float {
        if (v < 0.0) { return 0.0; }
        if (v > 1.0) { return 1.0; }
        return v;
    }

    //! The next sunrise or sunset as clock time.
    static function nextSunEvent(wx as WeatherModel, is24Hour as Boolean) as String {
        var clock = System.getClockTime();
        var now = clock.hour.toFloat() + clock.min.toFloat() / 60.0;
        var t = wx.sunriseHour;
        if (now >= wx.sunriseHour && now < wx.sunsetHour) { t = wx.sunsetHour; }
        var h = t.toNumber();
        var m = Math.round((t - h.toFloat()) * 60.0).toNumber();
        if (m >= 60) { m -= 60; h += 1; }
        h = h % 24;
        if (!is24Hour) { h = (h % 12 == 0) ? 12 : h % 12; }
        return h.toString() + ":" + m.format("%02d");
    }
}
