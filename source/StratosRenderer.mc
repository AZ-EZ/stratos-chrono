import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.Time;
import Toybox.Time.Gregorian;

//! Cached render options passed to StratosRenderer (keeps all Monkey C methods <= 9 args for CIQ 3.2 VMs).
class StratosRenderOpts {
    public var is24Hour as Boolean = true;
    public var tempUnitMode as Number = 0;
    public var windUnitMode as Number = 0;
    public var showDigitalTime as Boolean = true;
    public var showSeconds as Boolean = true;
    public var aodShowWeather as Boolean = true;
}

//! Pure rendering engine for Stratos Chrono (full dial, 1Hz bezel cursor, and AMOLED AOD).
class StratosRenderer {

    static function renderFull(
        dc as Graphics.Dc,
        w as Number,
        h as Number,
        nowInfo as Gregorian.Info,
        weather as WeatherModel,
        tel as TelemetryModel,
        pal as ThemePalette,
        opts as StratosRenderOpts
    ) as Void {
        var cx = w / 2;
        var cy = h / 2;
        var r = ((w < h) ? w : h) / 2;

        // 1. Deep Dial Canvas & Recessed Inner Disc
        dc.setColor(pal.bg, pal.bg);
        dc.clear();

        if (!pal.isMip) {
            dc.setColor(pal.dialInner, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(cx, cy, (r * 89) / 100);
        }

        // 2. Stepped Chapter Rehaut + Solar Horizon Arc (0.87R - 0.97R)
        drawChapterBezel(dc, cx, cy, r, weather, pal);

        // 3. Dedicated 0.845R Peripheral Second Cursor Track
        if (opts.showSeconds) {
            dc.setColor(pal.dialRing, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(1);
            dc.drawCircle(cx, cy, (r * 845) / 1000);
        }

        // 4. Upper Corner Power-Reserve Arcs (0.78R, labels safely inward at 0.60R)
        drawCornerBatteryArcs(dc, cx, cy, r, tel, pal);

        // 5. Upper-Center Machined Split-Bezel Chrono Aperture (HH:MM + Weekday Date)
        drawTopChronoBridge(dc, cx, cy, r, nowInfo, opts.is24Hour, opts.showDigitalTime, pal);

        // 6. Left Stage: Live Weather Nowcast & Circular Wind Compass (y <= cy + 0.09R)
        drawCurrentWeatherStage(dc, cx, cy, r, weather, pal, opts.tempUnitMode, opts.windUnitMode);

        // 7. Right Stage: Biometric & Barometric Telemetry (HR + Z1-Z5, Baro sparkline, Steps)
        drawTelemetryStage(dc, cx, cy, r, tel, pal);

        // 8. Lower Amphitheater: 4-Sector Radial Retrograde Meteo-Fan (210°..330°, r=0.21R..0.78R)
        drawRetrogradeMeteoFan(dc, cx, cy, r, weather, pal, opts.tempUnitMode);

        // 9. Truly Transparent Openwork Dauphine Hands (zero opaque center fill!)
        var hour12 = (nowInfo.hour % 12).toFloat() + (nowInfo.min.toFloat() / 60.0);
        var minF = nowInfo.min.toFloat() + (nowInfo.sec.toFloat() / 60.0);
        var hourAngle = Math.toRadians(90.0 - (hour12 * 30.0)).toFloat();
        var minAngle = Math.toRadians(90.0 - (minF * 6.0)).toFloat();

        drawOpenworkDauphineHand(dc, cx, cy, r, hourAngle, 0.54f, 0.044f, pal);
        drawOpenworkDauphineHand(dc, cx, cy, r, minAngle, 0.77f, 0.035f, pal);

        // 10. Peripheral Diamond Seconds Cursor along 0.845R track (never occludes dial data!)
        if (opts.showSeconds) {
            var secAngle = Math.toRadians(90.0 - (nowInfo.sec.toFloat() * 6.0)).toFloat();
            drawSecondCursor(dc, cx, cy, r, secAngle, pal);
        }

        // 11. 3-Layer Machined Center Pinion Cap
        var capOuter = (r * 46) / 1000;
        if (capOuter < 4) { capOuter = 4; }
        dc.setColor(pal.border, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(cx, cy, capOuter + 1);
        dc.setColor(pal.handLight, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(cx, cy, capOuter - 1);
        dc.setColor(pal.secondHand, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(cx, cy, (capOuter > 4) ? 2 : 1);
    }

    //! Draws burn-in-safe AMOLED Always-On Display (<8% lit pixels, >=4px per-minute pixel jump).
    static function renderAmoledAod(
        dc as Graphics.Dc,
        w as Number,
        h as Number,
        nowInfo as Gregorian.Info,
        weather as WeatherModel,
        tel as TelemetryModel,
        pal as ThemePalette,
        opts as StratosRenderOpts
    ) as Void {
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        var shiftX = ((nowInfo.min * 5) % 13) - 6;
        var shiftY = ((nowInfo.min * 3) % 13) - 6;
        var cx = (w / 2) + shiftX;
        var cy = (h / 2) + shiftY;
        var r = ((w < h) ? w : h) / 2;

        // Subtle 12-hour perimeter pips
        dc.setColor(0x334155, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(2);
        for (var i = 0; i < 12; i++) {
            var a = Math.toRadians(90.0 - (i * 30.0));
            var rIn = (r * 90) / 100;
            var rOut = (r * 95) / 100;
            dc.drawLine(
                cx + Math.round(rIn * Math.cos(a)).toNumber(),
                cy - Math.round(rIn * Math.sin(a)).toNumber(),
                cx + Math.round(rOut * Math.cos(a)).toNumber(),
                cy - Math.round(rOut * Math.sin(a)).toNumber()
            );
        }

        // Whisper-thin bracketed digital time
        var dispH = opts.is24Hour ? nowInfo.hour : (nowInfo.hour % 12 == 0 ? 12 : nowInfo.hour % 12);
        var timeStr = dispH.format("%02d") + ":" + nowInfo.min.format("%02d");
        var bw = (r * 46) / 100;
        var bh = (r * 19) / 100;
        var by = cy - (r * 54) / 100;
        dc.setColor(0x1E293B, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(1);
        dc.drawLine(cx - (bw / 2), by, cx - (bw / 2) + 8, by);
        dc.drawLine(cx - (bw / 2), by, cx - (bw / 2), by + 6);
        dc.drawLine(cx + (bw / 2), by, cx + (bw / 2) - 8, by);
        dc.drawLine(cx + (bw / 2), by, cx + (bw / 2), by + 6);
        dc.drawLine(cx - (bw / 2), by + bh, cx - (bw / 2) + 8, by + bh);
        dc.drawLine(cx - (bw / 2), by + bh, cx - (bw / 2), by + bh - 6);
        dc.drawLine(cx + (bw / 2), by + bh, cx + (bw / 2) - 8, by + bh);
        dc.drawLine(cx + (bw / 2), by + bh, cx + (bw / 2), by + bh - 6);

        dc.setColor(0x64748B, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, by + (bh / 2), Graphics.FONT_TINY, timeStr, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        // Compact weather + alpine storm/baro alert (ASCII safe, muted brightness)
        if (opts.aodShowWeather && weather.hasData) {
            var wStr = TelemetryModel.formatTemp(weather.currentTempC, opts.tempUnitMode);
            if (weather.nextAlertLabel.length() > 0) {
                wStr = wStr + " | " + weather.nextAlertLabel;
            }
            if (tel.stormDropAlert && tel.pressureValid) {
                wStr = wStr + " | !" + Math.round(tel.pressureHpa).toNumber().toString();
            }
            var wCol = (tel.stormDropAlert || weather.nextAlertSectorIdx >= 0) ? 0x9A6B2F : 0x4E7496;
            dc.setColor(wCol, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, cy + (r * 46) / 100, Graphics.FONT_XTINY, wStr, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }

        // Open-rail AOD hands with dimmed lume spearhead tips
        var hour12 = (nowInfo.hour % 12).toFloat() + (nowInfo.min.toFloat() / 60.0);
        var minF = nowInfo.min.toFloat();
        drawAodLumeHand(dc, cx, cy, r, Math.toRadians(90.0 - (hour12 * 30.0)).toFloat(), 0.54f, 0.044f, 0x64748B, 0x334155);
        drawAodLumeHand(dc, cx, cy, r, Math.toRadians(90.0 - (minF * 6.0)).toFloat(), 0.77f, 0.035f, 0x94A3B8, 0x475569);

        dc.setColor(0x64748B, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(cx, cy, 4);
    }

    //! Draws stepped chapter rehaut, 60 ticks, twin 12h batons, and unified Solar Horizon Arc.
    private static function drawChapterBezel(
        dc as Graphics.Dc,
        cx as Number,
        cy as Number,
        r as Number,
        weather as WeatherModel,
        pal as ThemePalette
    ) as Void {
        dc.setColor(pal.border, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(1);
        dc.drawCircle(cx, cy, (r * 89) / 100);

        for (var i = 0; i < 60; i++) {
            var a = Math.toRadians(90.0 - (i * 6.0));
            var cosA = Math.cos(a);
            var sinA = Math.sin(a);
            if (i % 5 == 0) {
                var isCardinal = (i % 15 == 0);
                var rIn = (r * (isCardinal ? 87 : 89)) / 100;
                var rOut = (r * 95) / 100;
                dc.setColor(isCardinal ? pal.accentPrimary : pal.tickMajor, Graphics.COLOR_TRANSPARENT);
                dc.setPenWidth(isCardinal ? (r >= 180 ? 3 : 2) : (r >= 180 ? 2 : 1));
                if (i == 0 && r >= 180) {
                    // Twin applied horological batons at 12 o'clock
                    dc.drawLine(cx - 4, cy - rIn, cx - 4, cy - rOut);
                    dc.drawLine(cx + 4, cy - rIn, cx + 4, cy - rOut);
                } else {
                    dc.drawLine(
                        cx + Math.round(rIn * cosA).toNumber(),
                        cy - Math.round(rIn * sinA).toNumber(),
                        cx + Math.round(rOut * cosA).toNumber(),
                        cy - Math.round(rOut * sinA).toNumber()
                    );
                }
            } else if (r >= 150) {
                var mIn = (r * 91) / 100;
                var mOut = (r * 94) / 100;
                dc.setColor(pal.tickMinor, Graphics.COLOR_TRANSPARENT);
                dc.setPenWidth(1);
                dc.drawLine(
                    cx + Math.round(mIn * cosA).toNumber(),
                    cy - Math.round(mIn * sinA).toNumber(),
                    cx + Math.round(mOut * cosA).toNumber(),
                    cy - Math.round(mOut * sinA).toNumber()
                );
            }
        }

        // Unified Top Solar Horizon Arc (128° clockwise to 52° at 0.97R) with sunrise/sunset ticks
        var solarR = (r * 97) / 100;
        dc.setColor(pal.border, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(r >= 180 ? 3 : 2);
        dc.drawArc(cx, cy, solarR, Graphics.ARC_CLOCKWISE, 128, 52);

        // Horizon anchor pips at sunrise (128°) and sunset (52°)
        dc.setPenWidth(1);
        for (var e = 0; e < 2; e++) {
            var ea = Math.toRadians(e == 0 ? 128.0 : 52.0);
            dc.setColor(e == 0 ? pal.solarArc : pal.accentPrimary, Graphics.COLOR_TRANSPARENT);
            dc.drawLine(
                cx + Math.round((solarR - 3) * Math.cos(ea)).toNumber(),
                cy - Math.round((solarR - 3) * Math.sin(ea)).toNumber(),
                cx + Math.round((solarR + 3) * Math.cos(ea)).toNumber(),
                cy - Math.round((solarR + 3) * Math.sin(ea)).toNumber()
            );
        }

        var prog = weather.solarProgress;
        var span = 76.0;
        var pipDeg = 128.0 - (prog * span);
        var activeCol = weather.isDaylight ? pal.solarArc : pal.accentPrimary;
        if (prog > 0.02) {
            dc.setColor(activeCol, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(r >= 180 ? 3 : 2);
            dc.drawArc(cx, cy, solarR, Graphics.ARC_CLOCKWISE, 128, Math.round(pipDeg).toNumber());
        }
        var pipRad = Math.toRadians(pipDeg);
        var px = cx + Math.round(solarR * Math.cos(pipRad)).toNumber();
        var py = cy - Math.round(solarR * Math.sin(pipRad)).toNumber();
        dc.setColor(activeCol, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(px, py, r >= 180 ? 4 : 3);
    }

    //! Draws upper-left Body Battery & upper-right Watch Battery arcs (0.78R) with labels inward (0.60R).
    private static function drawCornerBatteryArcs(
        dc as Graphics.Dc,
        cx as Number,
        cy as Number,
        r as Number,
        tel as TelemetryModel,
        pal as ThemePalette
    ) as Void {
        var arcR = (r * 78) / 100;
        var penW = (r >= 180) ? 5 : 3;
        var labelR = (r * 60) / 100;

        // Body Battery (158° clockwise to 126°, span 32°)
        dc.setColor(pal.dialRing, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(penW);
        dc.drawArc(cx, cy, arcR, Graphics.ARC_CLOCKWISE, 158, 126);
        if (tel.bodyBattery >= 0) {
            var bbRatio = tel.bodyBattery.toFloat() / 100.0;
            if (bbRatio > 1.0) { bbRatio = 1.0; }
            var endDeg = Math.round(158.0 - (bbRatio * 32.0)).toNumber();
            if (endDeg < 158) {
                dc.setColor(pal.accentPrimary, Graphics.COLOR_TRANSPARENT);
                dc.drawArc(cx, cy, arcR, Graphics.ARC_CLOCKWISE, 158, endDeg);
            }
        }
        var bbRad = Math.toRadians(142.0);
        var bbStr = (tel.bodyBattery >= 0) ? ("BB " + tel.bodyBattery.toString()) : "BB --";
        dc.setColor(pal.textSecondary, Graphics.COLOR_TRANSPARENT);
        dc.drawText(
            cx + Math.round(labelR * Math.cos(bbRad)).toNumber(),
            cy - Math.round(labelR * Math.sin(bbRad)).toNumber(),
            Graphics.FONT_XTINY,
            bbStr,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
        );

        // Watch Battery (54° clockwise to 22°, span 32°)
        dc.setColor(pal.dialRing, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(penW);
        dc.drawArc(cx, cy, arcR, Graphics.ARC_CLOCKWISE, 54, 22);
        var batRatio = tel.batteryPct.toFloat() / 100.0;
        if (batRatio > 1.0) { batRatio = 1.0; }
        var batCol = (tel.batteryPct <= 15) ? pal.accentAlert : ((tel.batteryPct <= 30) ? pal.accentSecondary : pal.accentGood);
        var batEndDeg = Math.round(54.0 - (batRatio * 32.0)).toNumber();
        if (batEndDeg < 54) {
            dc.setColor(batCol, Graphics.COLOR_TRANSPARENT);
            dc.drawArc(cx, cy, arcR, Graphics.ARC_CLOCKWISE, 54, batEndDeg);
        }
        var btRad = Math.toRadians(38.0);
        var btStr = tel.batteryPct.toString() + "%";
        if (tel.batteryDays >= 1.0) {
            btStr = btStr + " " + Math.round(tel.batteryDays).toNumber().toString() + "d";
        }
        dc.setColor(pal.textSecondary, Graphics.COLOR_TRANSPARENT);
        dc.drawText(
            cx + Math.round(labelR * Math.cos(btRad)).toNumber(),
            cy - Math.round(labelR * Math.sin(btRad)).toNumber(),
            Graphics.FONT_XTINY,
            btStr,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
        );
    }

    //! Draws machined avionics split-bracket digital chrono bridge + tracked weekday date.
    private static function drawTopChronoBridge(
        dc as Graphics.Dc,
        cx as Number,
        cy as Number,
        r as Number,
        nowInfo as Gregorian.Info,
        is24Hour as Boolean,
        showDigitalTime as Boolean,
        pal as ThemePalette
    ) as Void {
        var dayNames = ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"];
        var monthNames = ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"];
        var dowIdx = ((nowInfo.day_of_week as Number) - 1) % 7;
        var monIdx = ((nowInfo.month as Number) - 1) % 12;
        var dateStr = dayNames[dowIdx] + " " + nowInfo.day.format("%02d") + " " + monthNames[monIdx];

        dc.setColor(pal.accentPrimary, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, cy - (r * 68) / 100, Graphics.FONT_XTINY, dateStr, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        if (showDigitalTime) {
            var dispH = is24Hour ? nowInfo.hour : (nowInfo.hour % 12 == 0 ? 12 : nowInfo.hour % 12);
            var timeStr = dispH.format("%02d") + ":" + nowInfo.min.format("%02d");
            var boxW = (r * 54) / 100;
            var boxH = (r * 25) / 100;
            var boxX = cx - (boxW / 2);
            var boxY = cy - (r * 57) / 100;

            dc.setColor(pal.panelBg, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(boxX, boxY, boxW, boxH);

            // Chamfered top/bottom instrument rails + accent corner brackets (not a generic 1px box)
            dc.setColor(pal.border, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(1);
            dc.drawLine(boxX, boxY, boxX + boxW, boxY);
            dc.setColor(pal.dialRing, Graphics.COLOR_TRANSPARENT);
            dc.drawLine(boxX, boxY + boxH, boxX + boxW, boxY + boxH);

            var tickL = (r >= 180) ? 10 : 6;
            dc.setColor(pal.accentPrimary, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(r >= 180 ? 2 : 1);
            dc.drawLine(boxX, boxY, boxX + tickL, boxY);
            dc.drawLine(boxX, boxY, boxX, boxY + tickL);
            dc.drawLine(boxX + boxW, boxY, boxX + boxW - tickL, boxY);
            dc.drawLine(boxX + boxW, boxY, boxX + boxW, boxY + tickL);
            dc.drawLine(boxX, boxY + boxH, boxX + tickL, boxY + boxH);
            dc.drawLine(boxX, boxY + boxH, boxX, boxY + boxH - tickL);
            dc.drawLine(boxX + boxW, boxY + boxH, boxX + boxW - tickL, boxY + boxH);
            dc.drawLine(boxX + boxW, boxY + boxH, boxX + boxW, boxY + boxH - tickL);

            var timeFont = (r >= 160) ? Graphics.FONT_MEDIUM : Graphics.FONT_SMALL;
            dc.setColor(pal.textPrimary, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, boxY + (boxH / 2), timeFont, timeStr, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    //! Draws Left Stage strictly above Meteo-Fan wing (zero overlap).
    private static function drawCurrentWeatherStage(
        dc as Graphics.Dc,
        cx as Number,
        cy as Number,
        r as Number,
        weather as WeatherModel,
        pal as ThemePalette,
        tempUnitMode as Number,
        windUnitMode as Number
    ) as Void {
        var stageX = cx - (r * 45) / 100;
        var row1Y = cy - (r * 17) / 100;

        if (!weather.hasData) {
            dc.setColor(pal.textMuted, Graphics.COLOR_TRANSPARENT);
            dc.drawText(stageX, row1Y, Graphics.FONT_XTINY, "NO WX", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }

        // Row 1: Vector icon + Hero temperature
        var iconR = (r * 11) / 100;
        VectorIcons.drawWeatherIcon(dc, weather.condition, stageX - (r * 15) / 100, row1Y, iconR, weather.isDaylight, pal);

        var tempStr = TelemetryModel.formatTemp(weather.currentTempC, tempUnitMode);
        var tempFont = (r >= 160) ? Graphics.FONT_MEDIUM : Graphics.FONT_SMALL;
        dc.setColor(pal.textPrimary, Graphics.COLOR_TRANSPARENT);
        dc.drawText(stageX + (r * 13) / 100, row1Y, tempFont, tempStr, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        // Row 2: Condition + crisp space + Hi/Lo
        var row2Y = cy - (r * 2) / 100;
        var hiLoStr = WeatherModel.conditionLabel(weather.condition) + "  " +
            TelemetryModel.formatTemp(weather.highTempC, tempUnitMode) + "/" +
            TelemetryModel.formatTemp(weather.lowTempC, tempUnitMode);
        dc.setColor(pal.textSecondary, Graphics.COLOR_TRANSPARENT);
        dc.drawText(stageX, row2Y, Graphics.FONT_XTINY, hiLoStr, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        // Row 3: True circular Wind Compass Dial + Speed/Direction + Unit (always shown!)
        var row3Y = cy + (r * 85) / 1000;
        if (weather.hasWind) {
            var compR = (r >= 180) ? 9 : 6;
            var compX = stageX - (r * 24) / 100;
            drawWindCompassDial(dc, compX, row3Y, compR, weather.windBearingDeg, pal);

            var unitStr = (r >= 180) ? (" " + TelemetryModel.windUnitLabel(windUnitMode)) : TelemetryModel.windUnitLabel(windUnitMode).substring(0, 1);
            var windStr = WeatherModel.cardinalDirection(weather.windBearingDeg) + " " +
                TelemetryModel.formatWindSpeed(weather.windSpeedMs, windUnitMode) + unitStr;
            dc.setColor(pal.textMuted, Graphics.COLOR_TRANSPARENT);
            dc.drawText(stageX + (r * 6) / 100, row3Y, Graphics.FONT_XTINY, windStr, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    private static function drawWindCompassDial(
        dc as Graphics.Dc,
        cx as Number,
        cy as Number,
        compR as Number,
        bearingDeg as Number,
        pal as ThemePalette
    ) as Void {
        dc.setColor(pal.border, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(1);
        dc.drawCircle(cx, cy, compR);
        dc.setColor(pal.textMuted, Graphics.COLOR_TRANSPARENT);
        dc.drawPoint(cx, cy - compR);

        var toRad = Math.toRadians(90.0 - (bearingDeg + 180).toFloat());
        var inner = compR - 2;
        var tipX = cx + Math.round(inner * Math.cos(toRad)).toNumber();
        var tipY = cy - Math.round(inner * Math.sin(toRad)).toNumber();
        var tailX = cx - Math.round((inner * 0.75) * Math.cos(toRad)).toNumber();
        var tailY = cy + Math.round((inner * 0.75) * Math.sin(toRad)).toNumber();

        dc.setColor(pal.accentPrimary, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(compR >= 8 ? 2 : 1);
        dc.drawLine(tailX, tailY, tipX, tipY);

        var leftBarb = toRad + 2.45;
        var rightBarb = toRad - 2.45;
        var barbLen = (compR >= 8) ? 4.0 : 3.0;
        dc.drawLine(tipX, tipY, tipX + Math.round(barbLen * Math.cos(leftBarb)).toNumber(), tipY - Math.round(barbLen * Math.sin(leftBarb)).toNumber());
        dc.drawLine(tipX, tipY, tipX + Math.round(barbLen * Math.cos(rightBarb)).toNumber(), tipY - Math.round(barbLen * Math.sin(rightBarb)).toNumber());
    }

    //! Draws Right Stage: HR + Zone tag + Z1-Z5 bar, Barometer + vector arrow, Steps + goal bar.
    private static function drawTelemetryStage(
        dc as Graphics.Dc,
        cx as Number,
        cy as Number,
        r as Number,
        tel as TelemetryModel,
        pal as ThemePalette
    ) as Void {
        var stageX = cx + (r * 45) / 100;
        var row1Y = cy - (r * 19) / 100;
        var barW = (r * 36) / 100;
        var barX = stageX - (barW / 2);

        // Row 1: HR + Zone badge
        var zTag = (tel.hrZone > 0) ? (" Z" + tel.hrZone.toString()) : "";
        var hrStr = (tel.heartRate > 0) ? (tel.heartRate.toString() + " BPM" + zTag) : "-- BPM";
        var hrCol = (tel.hrZone >= 4) ? pal.accentAlert : ((tel.hrZone == 3) ? pal.accentSecondary : pal.textPrimary);
        dc.setColor(hrCol, Graphics.COLOR_TRANSPARENT);
        dc.drawText(stageX, row1Y, Graphics.FONT_XTINY, hrStr, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        var segW = (barW - 8) / 5;
        var barY = row1Y + (r * 6) / 100;
        for (var z = 1; z <= 5; z++) {
            var segCol = pal.border;
            if (tel.hrZone >= z) {
                segCol = (z <= 2) ? pal.accentPrimary : ((z == 3) ? pal.accentGood : ((z == 4) ? pal.accentSecondary : pal.accentAlert));
            }
            dc.setColor(segCol, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(barX + ((z - 1) * (segW + 2)), barY, segW, 3);
        }

        // Row 2: Barometric Pressure + Vector Trend Arrow
        var row2Y = cy - (r * 2) / 100;
        var pStr = tel.pressureValid ? (Math.round(tel.pressureHpa).toNumber().toString() + " hPa") : "-- hPa";
        if (tel.stormDropAlert) {
            pStr = "! " + pStr;
        }
        var pCol = tel.stormDropAlert ? pal.accentAlert : pal.textSecondary;
        dc.setColor(pCol, Graphics.COLOR_TRANSPARENT);
        dc.drawText(stageX - (r * 3) / 100, row2Y, Graphics.FONT_XTINY, pStr, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        if (tel.pressureValid) {
            var trendDir = 0;
            if (tel.stormDropAlert) {
                trendDir = -2;
            } else if (tel.pressureDelta6h <= -1.2) {
                trendDir = -1;
            } else if (tel.pressureDelta6h >= 1.2) {
                trendDir = 1;
            }
            drawBaroTrendVector(dc, stageX + (r * 22) / 100, row2Y, (r >= 180 ? 5 : 4), trendDir, pCol);
        }

        // Row 3: Daily Steps + Goal Progress Bar (strictly above 330° fan wing)
        var row3Y = cy + (r * 8) / 100;
        var stStr = TelemetryModel.formatCompactSteps(tel.steps) + " STP";
        dc.setColor(pal.textPrimary, Graphics.COLOR_TRANSPARENT);
        dc.drawText(stageX, row3Y, Graphics.FONT_XTINY, stStr, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        var stBarY = row3Y + (r * 55) / 1000;
        dc.setColor(pal.border, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(barX, stBarY, barW, 3);
        var fillW = Math.round(barW * tel.stepRatio).toNumber();
        if (fillW > 0) {
            dc.setColor((tel.stepRatio >= 1.0) ? pal.accentGood : pal.accentPrimary, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(barX, stBarY, fillW, 3);
        }
    }

    private static function drawBaroTrendVector(dc as Graphics.Dc, cx as Number, cy as Number, sz as Number, dir as Number, col as Number) as Void {
        dc.setColor(col, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(sz >= 5 ? 2 : 1);
        if (dir > 0) {
            dc.drawLine(cx, cy + sz, cx, cy - sz);
            dc.drawLine(cx - 3, cy - sz + 3, cx, cy - sz);
            dc.drawLine(cx + 3, cy - sz + 3, cx, cy - sz);
        } else if (dir < 0) {
            dc.drawLine(cx, cy - sz, cx, cy + sz);
            dc.drawLine(cx - 3, cy + sz - 3, cx, cy + sz);
            dc.drawLine(cx + 3, cy + sz - 3, cx, cy + sz);
            if (dir == -2) {
                dc.drawLine(cx + 5, cy - sz, cx + 5, cy + sz);
                dc.drawLine(cx + 3, cy + sz - 3, cx + 5, cy + sz);
                dc.drawLine(cx + 7, cy + sz - 3, cx + 5, cy + sz);
            }
        } else {
            dc.drawLine(cx - sz, cy, cx + sz, cy);
            dc.drawLine(cx + sz - 3, cy - 2, cx + sz, cy);
            dc.drawLine(cx + sz - 3, cy + 2, cx + sz, cy);
        }
    }

    //! Draws 4-Sector Radial Retrograde Meteo-Fan (210°..330°, r=0.21R..0.78R).
    //! Non-overlapping lanes:
    //!  - 0.75R..0.78R: 5-stop thermal rim (or unified amber storm highlight rim, no duplicate arc!)
    //!  - 0.68R: Hour label
    //!  - 0.56R: Vector weather icon
    //!  - 0.44R: Sector temperature
    //!  - 0.33R: High-contrast precip % (when >=15%, clear of inner bar!)
    //!  - 0.21R..0.265R: Radial precip curtain bar (strictly below 0.33R text!)
    private static function drawRetrogradeMeteoFan(
        dc as Graphics.Dc,
        cx as Number,
        cy as Number,
        r as Number,
        weather as WeatherModel,
        pal as ThemePalette,
        tempUnitMode as Number
    ) as Void {
        var rIn = (r * 21) / 100;
        var rOut = (r * 78) / 100;
        var startDeg = 210.0;
        var sectorSpan = 30.0;

        fillAnnularSector(dc, cx, cy, rIn, rOut, startDeg, 330.0, pal.panelBg);

        for (var i = 0; i < 4; i++) {
            var a0 = startDeg + (i * sectorSpan);
            var a1 = a0 + sectorSpan;
            var aCenter = a0 + (sectorSpan / 2.0);
            var sec = weather.sectors[i];
            var isAlert = (i == weather.nextAlertSectorIdx);

            // Unified storm/hazard beacon: exclusive vermilion-alert rim & inner frame (never confused with mild temps)
            if (isAlert && !pal.isMip) {
                fillAnnularSector(dc, cx, cy, rIn + 1, rOut - 1, a0 + 0.5, a1 - 0.5, pal.dialRing);
            }

            if (sec.valid) {
                var rimCol = isAlert ? pal.accentAlert : pal.thermalColor(sec.tempC);
                fillAnnularSector(dc, cx, cy, (r * 75) / 100, rOut, a0 + 1.0, a1 - 1.0, rimCol);
            }

            // Inner radial precip curtain bar strictly inside 0.21R..0.265R
            if (sec.valid && sec.precipChance >= 15) {
                var pFrac = sec.precipChance.toFloat() / 100.0;
                if (pFrac > 1.0) { pFrac = 1.0; }
                var pMaxR = (r * 265) / 1000;
                var pFillR = rIn + Math.round((pMaxR - rIn) * pFrac).toNumber();
                if (pFillR > rIn + 1) {
                    var pCol = isAlert ? pal.accentAlert : pal.precipColor;
                    fillAnnularSector(dc, cx, cy, rIn, pFillR, a0 + 1.2, a1 - 1.2, pCol);
                }
            }

            var cRad = Math.toRadians(aCenter);
            var cosC = Math.cos(cRad);
            var sinC = Math.sin(cRad);

            // Hour tag at 0.69R
            dc.setColor(isAlert ? pal.accentAlert : pal.textSecondary, Graphics.COLOR_TRANSPARENT);
            dc.drawText(
                cx + Math.round((r * 69) / 100 * cosC).toNumber(),
                cy - Math.round((r * 69) / 100 * sinC).toNumber(),
                Graphics.FONT_XTINY,
                WeatherModel.formatHourTag(sec.hour24),
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
            );

            if (sec.valid) {
                // Weather icon at 0.575R
                VectorIcons.drawWeatherIcon(
                    dc,
                    sec.condition,
                    cx + Math.round((r * 575) / 1000 * cosC).toNumber(),
                    cy - Math.round((r * 575) / 1000 * sinC).toNumber(),
                    (r * 58) / 1000,
                    (sec.hour24 >= 6 && sec.hour24 < 19),
                    pal
                );

                // Sector temp at 0.46R
                dc.setColor(pal.textPrimary, Graphics.COLOR_TRANSPARENT);
                dc.drawText(
                    cx + Math.round((r * 46) / 100 * cosC).toNumber(),
                    cy - Math.round((r * 46) / 100 * sinC).toNumber(),
                    Graphics.FONT_XTINY,
                    TelemetryModel.formatTemp(sec.tempC, tempUnitMode),
                    Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
                );

                // High-contrast Precip % at 0.345R (clear of inner bar and radial spokes)
                if (sec.precipChance >= 15) {
                    dc.setColor(isAlert ? pal.accentAlert : pal.accentPrimary, Graphics.COLOR_TRANSPARENT);
                    dc.drawText(
                        cx + Math.round((r * 345) / 1000 * cosC).toNumber(),
                        cy - Math.round((r * 345) / 1000 * sinC).toNumber(),
                        Graphics.FONT_XTINY,
                        sec.precipChance.toString() + "%",
                        Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
                    );
                }
            }
        }

        // Crisp inner/outer framing arcs & 5 radial spokes
        dc.setColor(pal.border, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(1);
        dc.drawArc(cx, cy, rIn, Graphics.ARC_COUNTER_CLOCKWISE, 210, 330);
        dc.drawArc(cx, cy, rOut, Graphics.ARC_COUNTER_CLOCKWISE, 210, 330);
        for (var k = 0; k <= 4; k++) {
            var sRad = Math.toRadians(startDeg + (k * sectorSpan));
            dc.drawLine(
                cx + Math.round(rIn * Math.cos(sRad)).toNumber(),
                cy - Math.round(rIn * Math.sin(sRad)).toNumber(),
                cx + Math.round(rOut * Math.cos(sRad)).toNumber(),
                cy - Math.round(rOut * Math.sin(sRad)).toNumber()
            );
        }
    }

    private static function fillAnnularSector(
        dc as Graphics.Dc,
        cx as Number,
        cy as Number,
        r0 as Number,
        r1 as Number,
        deg0 as Float,
        deg1 as Float,
        col as Number
    ) as Void {
        var pts = [] as Array<Graphics.Point2D>;
        var steps = 6;
        for (var i = 0; i <= steps; i++) {
            var a = Math.toRadians(deg0 + ((deg1 - deg0) * i.toFloat() / steps.toFloat()));
            pts.add([
                cx + Math.round(r1 * Math.cos(a)).toNumber(),
                cy - Math.round(r1 * Math.sin(a)).toNumber()
            ] as Graphics.Point2D);
        }
        for (var j = steps; j >= 0; j--) {
            var b = Math.toRadians(deg0 + ((deg1 - deg0) * j.toFloat() / steps.toFloat()));
            pts.add([
                cx + Math.round(r0 * Math.cos(b)).toNumber(),
                cy - Math.round(r0 * Math.sin(b)).toNumber()
            ] as Graphics.Point2D);
        }
        dc.setColor(col, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon(pts);
    }

    //! Ultra-sleek openwork Dauphine hands: slim crisp metallic bevel rails,
    //! open skeleton channel from 0.12L..0.86L, and compact luminous spearhead tip (0.86L..1.00L)
    //! so underlying NE 12 / 68 BPM / 14 deg stay 100% readable at every hand angle.
    private static function drawOpenworkDauphineHand(
        dc as Graphics.Dc,
        cx as Number,
        cy as Number,
        r as Number,
        angleRad as Float,
        lengthFrac as Float,
        halfWidthFrac as Float,
        pal as ThemePalette
    ) as Void {
        var len = r * lengthFrac;
        var hw = r * halfWidthFrac;
        if (hw < 3.0) { hw = 3.0; }

        var ux = Math.cos(angleRad);
        var uy = -Math.sin(angleRad);
        var rx = -uy;
        var ry = ux;

        var baseD = r * 0.08;
        var shD = len * 0.85;
        var railStroke = (r >= 180) ? 2 : 1;

        var pBLeftX = cx + Math.round(baseD * ux - (hw * 0.55) * rx).toNumber();
        var pBLeftY = cy + Math.round(baseD * uy - (hw * 0.55) * ry).toNumber();
        var pBRightX = cx + Math.round(baseD * ux + (hw * 0.55) * rx).toNumber();
        var pBRightY = cy + Math.round(baseD * uy + (hw * 0.55) * ry).toNumber();
        var pSLeftX = cx + Math.round(shD * ux - hw * rx).toNumber();
        var pSLeftY = cy + Math.round(shD * uy - hw * ry).toNumber();
        var pSRightX = cx + Math.round(shD * ux + hw * rx).toNumber();
        var pSRightY = cy + Math.round(shD * uy + hw * ry).toNumber();
        var pTipX = cx + Math.round(len * ux).toNumber();
        var pTipY = cy + Math.round(len * uy).toNumber();

        // Crisp slim faceted openwork rails (no bulky slabs covering telemetry!)
        dc.setPenWidth(railStroke);
        dc.setColor(pal.handLight, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(pBLeftX, pBLeftY, pSLeftX, pSLeftY);
        dc.drawLine(pBLeftX, pBLeftY, pBRightX, pBRightY);

        dc.setColor(pal.handShadow, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(pBRightX, pBRightY, pSRightX, pSRightY);
        if (r >= 180) {
            dc.setColor(pal.handLight, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(1);
            dc.drawLine(pBRightX, pBRightY, pSRightX, pSRightY);
        }

        // Hollow faceted arrowhead frame (100% transparent interior so telemetry at 0.45R never blurs)
        dc.setColor(pal.handLight, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(railStroke);
        dc.drawLine(pSLeftX, pSLeftY, pTipX, pTipY);

        dc.setColor(pal.handShadow, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(pSRightX, pSRightY, pTipX, pTipY);
        if (r >= 180) {
            dc.setColor(pal.handLight, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(1);
            dc.drawLine(pSRightX, pSRightY, pTipX, pTipY);
        }

        // Tiny precision luminous extreme tip (0.93L..1.00L)
        var lumeTip = [
            [cx + Math.round((len * 0.92) * ux).toNumber(), cy + Math.round((len * 0.92) * uy).toNumber()] as Graphics.Point2D,
            [cx + Math.round((len * 0.94) * ux - (hw * 0.35) * rx).toNumber(), cy + Math.round((len * 0.94) * uy - (hw * 0.35) * ry).toNumber()] as Graphics.Point2D,
            [pTipX, pTipY] as Graphics.Point2D,
            [cx + Math.round((len * 0.94) * ux + (hw * 0.35) * rx).toNumber(), cy + Math.round((len * 0.94) * uy + (hw * 0.35) * ry).toNumber()] as Graphics.Point2D
        ] as Array<Graphics.Point2D>;
        dc.setColor(pal.handLume, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon(lumeTip);
    }

    private static function drawAodLumeHand(
        dc as Graphics.Dc,
        cx as Number,
        cy as Number,
        r as Number,
        angleRad as Float,
        lengthFrac as Float,
        halfWidthFrac as Float,
        railCol as Number,
        tipCol as Number
    ) as Void {
        var len = r * lengthFrac;
        var hw = r * halfWidthFrac;
        var ux = Math.cos(angleRad);
        var uy = -Math.sin(angleRad);
        var rx = -uy;
        var ry = ux;

        var bx = cx + Math.round((r * 0.08) * ux).toNumber();
        var by = cy + Math.round((r * 0.08) * uy).toNumber();
        var shD = len * 0.74;
        var skEnd = len * 0.72;
        var lx = cx + Math.round(shD * ux - hw * rx).toNumber();
        var ly = cy + Math.round(shD * uy - hw * ry).toNumber();
        var rxp = cx + Math.round(shD * ux + hw * rx).toNumber();
        var ryp = cy + Math.round(shD * uy + hw * ry).toNumber();
        var tx = cx + Math.round(len * ux).toNumber();
        var ty = cy + Math.round(len * uy).toNumber();

        // Soft dimmed lume spearhead fill + smooth 2px skeleton rails
        var tipPts = [
            [cx + Math.round(skEnd * ux).toNumber(), cy + Math.round(skEnd * uy).toNumber()] as Graphics.Point2D,
            [lx, ly] as Graphics.Point2D,
            [tx, ty] as Graphics.Point2D,
            [rxp, ryp] as Graphics.Point2D
        ] as Array<Graphics.Point2D>;
        dc.setColor(tipCol, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon(tipPts);

        dc.setColor(railCol, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(2);
        dc.drawLine(bx, by, lx, ly);
        dc.drawLine(lx, ly, tx, ty);
        dc.drawLine(tx, ty, rxp, ryp);
        dc.drawLine(rxp, ryp, bx, by);
    }

    //! Peripheral diamond seconds cursor gliding along the 0.845R track (identical on AMOLED & MIP).
    static function drawSecondCursor(
        dc as Graphics.Dc,
        cx as Number,
        cy as Number,
        r as Number,
        angleRad as Float,
        pal as ThemePalette
    ) as Void {
        var pipR = (r * 845) / 1000;
        var ux = Math.cos(angleRad);
        var uy = -Math.sin(angleRad);
        var rx = -uy;
        var ry = ux;
        var px = cx + Math.round(pipR * ux).toNumber();
        var py = cy + Math.round(pipR * uy).toNumber();

        var rad = (r >= 180) ? 4.0 : 2.5;
        var pts = [
            [px + Math.round(rad * ux).toNumber(), py + Math.round(rad * uy).toNumber()] as Graphics.Point2D,
            [px + Math.round(rad * 0.7 * rx).toNumber(), py + Math.round(rad * 0.7 * ry).toNumber()] as Graphics.Point2D,
            [px - Math.round(rad * ux).toNumber(), py - Math.round(rad * uy).toNumber()] as Graphics.Point2D,
            [px - Math.round(rad * 0.7 * rx).toNumber(), py - Math.round(rad * 0.7 * ry).toNumber()] as Graphics.Point2D
        ] as Array<Graphics.Point2D>;
        dc.setColor(pal.secondHand, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon(pts);
    }
}
