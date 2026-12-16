import Toybox.Activity;
import Toybox.ActivityMonitor;
import Toybox.Lang;
import Toybox.Math;
import Toybox.SensorHistory;
import Toybox.System;
import Toybox.Time;
import Toybox.UserProfile;

//! Collects 5 telemetry & biometric fields: Heart Rate (+zone), Barometer (+6h storm trend),
//! Steps (+goal ratio), Body Battery, and Watch Battery (+estimated days).
class TelemetryModel {
    public var heartRate as Number = 0;
    public var hrZone as Number = 0; // 0 = unknown, 1..5 = Z1..Z5
    public var steps as Number = 0;
    public var stepGoal as Number = 10000;
    public var stepRatio as Float = 0.0;
    public var pressureHpa as Float = 0.0;
    public var pressureDelta6h as Float = 0.0;
    public var pressureValid as Boolean = false;
    public var stormDropAlert as Boolean = false;
    public var bodyBattery as Number = -1;
    public var batteryPct as Number = 100;
    public var batteryDays as Float = 0.0;

    // Extra fenix 6 data for the configurable fields (-1 / null = not available on this watch)
    public var calories as Number = -1;
    public var distanceCm as Number = -1;
    public var floors as Number = -1;
    public var floorsGoal as Number = 10;
    public var intensityWeek as Number = -1;
    public var intensityGoal as Number = 150;
    public var activeToday as Number = -1;
    public var stress as Number = -1;
    public var spo2 as Number = -1;
    public var respiration as Number = -1;
    public var recoveryHours as Number = -1;
    public var altitudeM as Float? = null;
    public var deviceTempC as Float? = null;
    public var notifications as Number = 0;
    public var alarms as Number = 0;
    public var phoneConnected as Boolean = false;

    function refresh() as Void {
        refreshHeartRate();
        refreshSteps();
        refreshPressure();
        refreshBodyBattery();
        refreshBattery();
        try { refreshExtra(); } catch (e) { }
    }

    private function newest(iter) {
        if (iter == null) { return null; }
        var sample = iter.next();
        while (sample != null) {
            if (sample.data != null) { return sample.data; }
            sample = iter.next();
        }
        return null;
    }

    private function refreshExtra() as Void {
        var am = ActivityMonitor.getInfo();
        if (am != null) {
            calories = (am.calories != null) ? (am.calories as Number) : -1;
            distanceCm = (am.distance != null) ? (am.distance as Number) : -1;
            if (am has :floorsClimbed && am.floorsClimbed != null) {
                floors = am.floorsClimbed as Number;
                if (am has :floorsClimbedGoal && am.floorsClimbedGoal != null && (am.floorsClimbedGoal as Number) > 0) { floorsGoal = am.floorsClimbedGoal as Number; }
            }
            if (am has :activeMinutesWeek && am.activeMinutesWeek != null) {
                intensityWeek = (am.activeMinutesWeek as ActivityMonitor.ActiveMinutes).total as Number;
                if (am has :activeMinutesWeekGoal && am.activeMinutesWeekGoal != null && (am.activeMinutesWeekGoal as Number) > 0) { intensityGoal = am.activeMinutesWeekGoal as Number; }
            }
            if (am has :activeMinutesDay && am.activeMinutesDay != null) {
                activeToday = (am.activeMinutesDay as ActivityMonitor.ActiveMinutes).total as Number;
            }
            if (am has :respirationRate && am.respirationRate != null) { respiration = (am.respirationRate as Numeric).toNumber(); }
            if (am has :timeToRecovery && am.timeToRecovery != null) { recoveryHours = (am.timeToRecovery as Numeric).toNumber(); }
        }
        if (SensorHistory has :getStressHistory) {
            var v = newest(SensorHistory.getStressHistory({ :period => 1, :order => SensorHistory.ORDER_NEWEST_FIRST }));
            stress = (v != null) ? (v as Numeric).toNumber() : -1;
        }
        if (SensorHistory has :getOxygenSaturationHistory) {
            var v = newest(SensorHistory.getOxygenSaturationHistory({ :period => 1, :order => SensorHistory.ORDER_NEWEST_FIRST }));
            spo2 = (v != null) ? (v as Numeric).toNumber() : -1;
        }
        var act = Activity.getActivityInfo();
        altitudeM = null;
        if (act != null && act.altitude != null) {
            altitudeM = (act.altitude as Numeric).toFloat();
        } else if (SensorHistory has :getElevationHistory) {
            var v = newest(SensorHistory.getElevationHistory({ :period => 1, :order => SensorHistory.ORDER_NEWEST_FIRST }));
            if (v != null) { altitudeM = (v as Numeric).toFloat(); }
        }
        deviceTempC = null;
        if (SensorHistory has :getTemperatureHistory) {
            var v = newest(SensorHistory.getTemperatureHistory({ :period => 1, :order => SensorHistory.ORDER_NEWEST_FIRST }));
            if (v != null) { deviceTempC = (v as Numeric).toFloat(); }
        }
        var ds = System.getDeviceSettings();
        notifications = (ds.notificationCount != null) ? ds.notificationCount : 0;
        alarms = (ds.alarmCount != null) ? ds.alarmCount : 0;
        phoneConnected = ds.phoneConnected;
    }

    private function refreshHeartRate() as Void {
        var info = Activity.getActivityInfo();
        var hr = 0;
        if (info != null && info.currentHeartRate != null) {
            hr = info.currentHeartRate as Number;
        }
        if (hr <= 0 && (ActivityMonitor has :getHeartRateHistory)) {
            var hist = ActivityMonitor.getHeartRateHistory(1, true);
            if (hist != null) {
                var sample = hist.next();
                if (sample != null && sample.heartRate != null && sample.heartRate != ActivityMonitor.INVALID_HR_SAMPLE) {
                    hr = sample.heartRate as Number;
                }
            }
        }
        heartRate = hr;
        hrZone = computeHrZone(hr);
    }

    private function computeHrZone(hr as Number) as Number {
        if (hr <= 0) { return 0; }
        var zones = UserProfile.getHeartRateZones(UserProfile.HR_ZONE_SPORT_GENERIC);
        if (zones == null || zones.size() < 6) {
            if (hr < 110) { return 1; }
            if (hr < 130) { return 2; }
            if (hr < 150) { return 3; }
            if (hr < 168) { return 4; }
            return 5;
        }
        if (hr < zones[1]) { return 1; }
        if (hr < zones[2]) { return 2; }
        if (hr < zones[3]) { return 3; }
        if (hr < zones[4]) { return 4; }
        return 5;
    }

    private function refreshSteps() as Void {
        var amInfo = ActivityMonitor.getInfo();
        if (amInfo != null) {
            steps = (amInfo.steps != null) ? (amInfo.steps as Number) : 0;
            stepGoal = (amInfo.stepGoal != null && (amInfo.stepGoal as Number) > 0)
                ? (amInfo.stepGoal as Number)
                : 10000;
            stepRatio = steps.toFloat() / stepGoal.toFloat();
            if (stepRatio > 1.0) { stepRatio = 1.0; }
        }
    }

    private function refreshPressure() as Void {
        pressureValid = false;
        pressureDelta6h = 0.0;
        stormDropAlert = false;

        if (!(SensorHistory has :getPressureHistory)) {
            return;
        }

        var iter = SensorHistory.getPressureHistory({
            :period => new Time.Duration(6 * 3600),
            :order => SensorHistory.ORDER_NEWEST_FIRST
        });

        var newest = iter.next();
        if (newest == null || newest.data == null) {
            return;
        }

        pressureHpa = (newest.data as Numeric).toFloat() / 100.0;
        pressureValid = true;

        var oldestVal = (newest.data as Numeric).toFloat();
        var sample = iter.next();
        while (sample != null) {
            if (sample.data != null) {
                oldestVal = (sample.data as Numeric).toFloat();
            }
            sample = iter.next();
        }

        pressureDelta6h = pressureHpa - (oldestVal / 100.0);
        if (pressureDelta6h <= -3.5) {
            stormDropAlert = true;
        }
    }

    private function refreshBodyBattery() as Void {
        bodyBattery = -1;
        if (!(SensorHistory has :getBodyBatteryHistory)) {
            return;
        }
        var iter = SensorHistory.getBodyBatteryHistory({
            :period => 1,
            :order => SensorHistory.ORDER_NEWEST_FIRST
        });
        var sample = iter.next();
        if (sample != null && sample.data != null) {
            bodyBattery = (sample.data as Numeric).toNumber();
        }
    }

    private function refreshBattery() as Void {
        var stats = System.getSystemStats();
        batteryPct = (stats.battery as Numeric).toNumber();
        if (stats has :batteryInDays && stats.batteryInDays != null) {
            batteryDays = (stats.batteryInDays as Numeric).toFloat();
        } else {
            batteryDays = 0.0;
        }
    }

    static function formatTemp(tempC as Float, unitMode as Number) as String {
        var useFahrenheit = false;
        if (unitMode == 2) {
            useFahrenheit = true;
        } else if (unitMode == 0) {
            var dev = System.getDeviceSettings();
            if (dev.temperatureUnits == System.UNIT_STATUTE) {
                useFahrenheit = true;
            }
        }
        var val = useFahrenheit ? ((tempC * 9.0 / 5.0) + 32.0) : tempC;
        return Math.round(val).toNumber().toString() + "°";
    }

    static function formatWindSpeed(ms as Float, windMode as Number) as String {
        var val = ms * 3.6;
        if (windMode == 1) {
            val = ms * 2.23694;
        } else if (windMode == 2) {
            val = ms;
        } else if (windMode == 3) {
            val = ms * 1.94384;
        }
        return Math.round(val).toNumber().toString();
    }

    static function windUnitLabel(windMode as Number) as String {
        if (windMode == 1) { return "mph"; }
        if (windMode == 2) { return "m/s"; }
        if (windMode == 3) { return "kt"; }
        return "km/h";
    }

    static function formatCompactSteps(s as Number) as String {
        if (s >= 10000) {
            return (s.toFloat() / 1000.0).format("%.1f") + "k";
        }
        return s.toString();
    }
}
