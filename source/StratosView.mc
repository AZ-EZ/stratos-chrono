import Toybox.Application.Properties;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.WatchUi;

//! Main WatchFace View managing display lifecycle, cached palettes, AOD, and 1Hz MIP partial updates.
class StratosView extends WatchUi.WatchFace {
    private var _isSleeping as Boolean = false;
    private var _partialUpdatesAllowed as Boolean = true;
    private var _lastRefreshSec as Number = -1;

    private var _themeId as Number = 0;
    private var _forecastStepHours as Number = 3;
    private var _tempUnitMode as Number = 0;
    private var _windUnitMode as Number = 0;
    private var _showSeconds as Boolean = true;
    private var _showDigitalTime as Boolean = true;
    private var _aodShowWeather as Boolean = true;

    private var _isBurnInAmoled as Boolean = false;
    private var _cachedPalette as ThemePalette?;
    private var _hasPrevSecPip as Boolean = false;
    private var _prevSecPx as Number = 0;
    private var _prevSecPy as Number = 0;
    private var _prevSec as Number = 0;

    private var _weather as WeatherModel;
    private var _telemetry as TelemetryModel;
    private var _renderOpts as StratosRenderOpts;

    function initialize() {
        WatchFace.initialize();
        _weather = new WeatherModel();
        _telemetry = new TelemetryModel();
        _renderOpts = new StratosRenderOpts();
        reloadSettings();
    }

    function reloadSettings() as Void {
        _themeId = readNumberProp("ThemeId", 0);
        _forecastStepHours = readNumberProp("ForecastStepHours", 3);
        _tempUnitMode = readNumberProp("TempUnitMode", 0);
        _windUnitMode = readNumberProp("WindUnitMode", 0);
        _showSeconds = readBoolProp("ShowSeconds", true);
        _showDigitalTime = readBoolProp("ShowDigitalTime", true);
        _aodShowWeather = readBoolProp("AodShowWeather", true);

        var dev = System.getDeviceSettings();
        _isBurnInAmoled = (dev has :requiresBurnInProtection) ? dev.requiresBurnInProtection : false;
        _cachedPalette = new ThemePalette(_themeId, !_isBurnInAmoled);
        _lastRefreshSec = -1;

        WeatherIcons.clear();
        migrateLayout();

        // Configurable fields: type, size, bold and colour for each of the 7 slots (2 and 4 retired in 1.1.3).
        // Slot 7 is the top box: -1 digital time, 0 off, or any field (1.2.4; replaces the ShowDigitalTime switch).
        var defaults = [1, 2, 12, 21, 21, 7, 14, -1];
        for (var i = 0; i < 8; i++) {
            var t = readNumberProp("F" + i + "Type", defaults[i]);
            var lo = (i == 7) ? -1 : 0;
            _renderOpts.fieldType[i] = (t >= lo && t < FieldData.COUNT) ? t : defaults[i];
            var z = readNumberProp("F" + i + "Size", 1);
            _renderOpts.fieldSize[i] = (z >= 0 && z <= 2) ? z : 1;
            _renderOpts.fieldBold[i] = readBoolProp("F" + i + "Bold", false);
            var c = readNumberProp("F" + i + "Color", -1);
            _renderOpts.fieldColor[i] = (c >= 0 && c <= 0xFFFFFF) ? c : -1;
        }
        // Someone who had switched the time box off keeps it off.
        if (!_showDigitalTime && _renderOpts.fieldType[7] == -1) { _renderOpts.fieldType[7] = 0; }
    }

    //! New backup weather arrived: read it on the next draw.
    function forceRefresh() as Void {
        _lastRefreshSec = -1;
    }

    //! 1.1.3 dropped the third row on each side. Someone who set those rows up keeps the data: a retired row moves
    //! into the remaining row above it when that row still shows its old default.
    private function migrateLayout() as Void {
        if (readNumberProp("LayoutVer", 1) >= 2) { return; }
        try {
            // right: old defaults were F1 barometer (12), F2 steps (2); left: F3 high/low (19), F4 wind (21)
            if (readNumberProp("F1Type", 12) == 12) { copySlot(2, 1); }
            if (readNumberProp("F3Type", 19) == 19) { copySlot(4, 3); }
            Properties.setValue("LayoutVer", 2);
        } catch (e) {
        }
    }

    private function copySlot(from as Number, to as Number) as Void {
        var t = readNumberProp("F" + from + "Type", 0);
        if (t <= 0) { return; }
        Properties.setValue("F" + to + "Type", t);
        Properties.setValue("F" + to + "Size", readNumberProp("F" + from + "Size", 1));
        Properties.setValue("F" + to + "Bold", readBoolProp("F" + from + "Bold", false));
        Properties.setValue("F" + to + "Color", readNumberProp("F" + from + "Color", -1));
    }

    function onHide() as Void {
        WeatherIcons.clear();
    }

    function disablePartialUpdates() as Void {
        _partialUpdatesAllowed = false;
    }

    function onLayout(dc as Graphics.Dc) as Void {
    }

    function onShow() as Void {
        _lastRefreshSec = -1;
        _hasPrevSecPip = false;
    }

    function onEnterSleep() as Void {
        _isSleeping = true;
        _hasPrevSecPip = false;
        WatchUi.requestUpdate();
    }

    function onExitSleep() as Void {
        _isSleeping = false;
        _hasPrevSecPip = false;
        WatchUi.requestUpdate();
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        dc.clearClip();
        _hasPrevSecPip = false;

        var now = Time.now();
        var nowSec = now.value();
        if (_lastRefreshSec < 0 || (nowSec - _lastRefreshSec) >= 60) {
            _weather.refresh(_forecastStepHours, now);
            _telemetry.refresh();
            _lastRefreshSec = nowSec;
        }

        var dev = System.getDeviceSettings();
        _isBurnInAmoled = (dev has :requiresBurnInProtection) ? dev.requiresBurnInProtection : false;
        var pal = _cachedPalette;
        if (pal == null) {
            pal = new ThemePalette(_themeId, !_isBurnInAmoled);
            _cachedPalette = pal;
        }

        var nowInfo = Gregorian.info(now, Time.FORMAT_SHORT);
        var w = dc.getWidth();
        var h = dc.getHeight();

        _renderOpts.is24Hour = dev.is24Hour;
        _renderOpts.tempUnitMode = _tempUnitMode;
        _renderOpts.windUnitMode = _windUnitMode;
        _renderOpts.showDigitalTime = _showDigitalTime;
        _renderOpts.aodShowWeather = _aodShowWeather;

        if (_isSleeping && _isBurnInAmoled) {
            StratosRenderer.renderAmoledAod(
                dc, w, h, nowInfo,
                _weather, _telemetry, pal, _renderOpts
            );
            return;
        }

        var showSecNow = _showSeconds && (!_isSleeping || !_isBurnInAmoled);
        _renderOpts.showSeconds = showSecNow;
        StratosRenderer.renderFull(
            dc, w, h, nowInfo,
            _weather, _telemetry, pal, _renderOpts
        );

        // Record initial MIP orbital pip position so first onPartialUpdate erases cleanly
        if (!_isBurnInAmoled && showSecNow) {
            var cx = w / 2;
            var cy = h / 2;
            var r = ((w < h) ? w : h) / 2;
            var pipR = (r * 845) / 1000;
            var secAngle = Math.toRadians(90.0 - (nowInfo.sec.toFloat() * 6.0));
            _prevSecPx = cx + Math.round(pipR * Math.cos(secAngle)).toNumber();
            _prevSecPy = cy - Math.round(pipR * Math.sin(secAngle)).toNumber();
            _prevSec = nowInfo.sec;
            _hasPrevSecPip = true;
        }
    }

    //! Power-budgeted 1Hz partial update for MIP displays: moves peripheral diamond cursor along 0.845R track.
    function onPartialUpdate(dc as Graphics.Dc) as Void {
        if (!_partialUpdatesAllowed || !_showSeconds || _isBurnInAmoled) {
            return;
        }

        var pal = _cachedPalette;
        if (pal == null) {
            return;
        }

        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;
        var cy = h / 2;
        var r = ((w < h) ? w : h) / 2;
        var pipR = (r * 845) / 1000;

        if (_hasPrevSecPip) {
            dc.setClip(_prevSecPx - 3, _prevSecPy - 3, 7, 7);
            dc.setColor(pal.bg, pal.bg);
            dc.clear();
            dc.setColor(pal.dialRing, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(1);
            dc.drawCircle(cx, cy, pipR);
            StratosRenderer.drawNumeralNear(dc, cx, cy, r, _prevSec, pal);
        }

        var nowInfo = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        var secAngle = Math.toRadians(90.0 - (nowInfo.sec.toFloat() * 6.0)).toFloat();
        var px = cx + Math.round(pipR * Math.cos(secAngle)).toNumber();
        var py = cy - Math.round(pipR * Math.sin(secAngle)).toNumber();

        dc.setClip(px - 3, py - 3, 7, 7);
        dc.setColor(pal.bg, pal.bg);
        dc.clear();
        StratosRenderer.drawNumeralNear(dc, cx, cy, r, nowInfo.sec, pal);
        StratosRenderer.drawSecondCursor(dc, cx, cy, r, secAngle, pal);
        dc.clearClip();
        _prevSec = nowInfo.sec;

        _prevSecPx = px;
        _prevSecPy = py;
        _hasPrevSecPip = true;
    }

    private function readNumberProp(key as String, fallback as Number) as Number {
        var val = Properties.getValue(key);
        // Some phone app versions hand a list setting back as text.
        if (val instanceof String) { val = (val as String).toNumber(); }
        return (val instanceof Number) ? (val as Number) : fallback;
    }

    private function readBoolProp(key as String, fallback as Boolean) as Boolean {
        var val = Properties.getValue(key);
        if (val instanceof Number) { return (val as Number) != 0; }
        return (val instanceof Boolean) ? (val as Boolean) : fallback;
    }
}
