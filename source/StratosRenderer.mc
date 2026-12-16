import Toybox.Graphics;
import Toybox.WatchUi;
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
    // Configurable fields, by slot: 0-2 right column (top, middle, bottom), 3-4 left (middle, bottom),
    // 5 upper-left arc, 6 upper-right arc.
    public var fieldType as Array<Number> = [1, 12, 2, 19, 21, 7, 14, -1] as Array<Number>;
    public var fieldSize as Array<Number> = [1, 1, 1, 1, 1, 1, 1, 1] as Array<Number>;
    public var fieldBold as Array<Boolean> = [false, false, false, false, false, false, false, false] as Array<Boolean>;
    public var fieldColor as Array<Number> = [-1, -1, -1, -1, -1, -1, -1, -1] as Array<Number>;
    public var fd as FieldData = new FieldData();
    public var cx as Number = 0;
    public var cy as Number = 0;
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
        opts.cx = cx;
        opts.cy = cy;

        // 1. Deep Dial Canvas & Recessed Inner Disc
        if (dc has :setAntiAlias) {
            // Smooth edges on high-density AMOLED screens; MIP glyphs sit on whole pixels and stay crisp without it.
            dc.setAntiAlias(!pal.isMip);
        }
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
        drawCornerBatteryArcs(dc, cx, cy, r, tel, pal, weather, opts);

        // 5. Upper-Center Machined Split-Bezel Chrono Aperture (HH:MM + Weekday Date)
        drawTopChronoBridge(dc, cx, cy, r, nowInfo, pal, tel, weather, opts);

        // 6. Left Stage: Live Weather Nowcast & Circular Wind Compass (y <= cy + 0.09R)
        drawCurrentWeatherStage(dc, cx, cy, r, weather, pal, tel, opts);

        // 7. Right Stage: Biometric & Barometric Telemetry (HR + Z1-Z5, Baro sparkline, Steps)
        drawTelemetryStage(dc, cx, cy, r, tel, pal, weather, opts);

        // 8. Lower Amphitheater: 4-Sector Radial Retrograde Meteo-Fan (210°..330°, r=0.21R..0.78R)
        drawRetrogradeMeteoFan(dc, cx, cy, r, weather, pal, opts.tempUnitMode);

        // 9. Truly Transparent Openwork Dauphine Hands (zero opaque center fill!)
        var hour12 = (nowInfo.hour % 12).toFloat() + (nowInfo.min.toFloat() / 60.0);
        var minF = nowInfo.min.toFloat() + (nowInfo.sec.toFloat() / 60.0);
        var hourAngle = Math.toRadians(90.0 - (hour12 * 30.0)).toFloat();
        var minAngle = Math.toRadians(90.0 - (minF * 6.0)).toFloat();

        drawOpenworkDauphineHand(dc, cx, cy, r, hourAngle, 0.54f, 0.058f, pal);
        drawOpenworkDauphineHand(dc, cx, cy, r, minAngle, 0.77f, 0.045f, pal);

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

        // Burn-in shift: 8 points of a convex octagon (radius ~5 px), visited 135 degrees apart each minute.
        // No three consecutive positions are collinear, so a line (hand rail, pip) never sits on the same pixels
        // for more than 2 minutes, even when the jump runs along its own direction.
        var p = nowInfo.min % 8;
        var shiftX = [5, -4, 0, 4, -5, 4, 0, -4][p];
        var shiftY = [0, 4, -5, 4, 0, -4, 5, -4][p];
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
        drawAodLumeHand(dc, cx, cy, r, Math.toRadians(90.0 - (hour12 * 30.0)).toFloat(), 0.54f, 0.058f, 0x64748B, 0x334155);
        drawAodLumeHand(dc, cx, cy, r, Math.toRadians(90.0 - (minF * 6.0)).toFloat(), 0.77f, 0.045f, 0x94A3B8, 0x475569);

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
        for (var i = 0; i < 60; i++) {
            var a = Math.toRadians(90.0 - (i * 6.0));
            var cosA = Math.cos(a);
            var sinA = Math.sin(a);
            if (i % 5 == 0) {
                // Hour positions carry numerals (drawn below) instead of tick marks.
                continue;
            }
            if (i % 5 == 1 || i % 5 == 4) {
                continue;
            }
            if (false) {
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

        WeatherIcons.hiddenNumeral = skyHiddenNumeral(weather);
        for (var hr = 1; hr <= 12; hr++) {
            if (hr != WeatherIcons.hiddenNumeral) { drawNumeral(dc, cx, cy, r, hr, pal); }
        }

        drawSkyRing(dc, cx, cy, r, weather, pal);
    }

    //! Ring angle (Garmin degrees: 0 = 3 o'clock, counter-clockwise positive) for a local hour. Solar noon sits at
    //! 12 o'clock and solar midnight at 6; time runs clockwise at 15 degrees an hour, so the sun rises on the left.
    private static function skyDeg(h as Float, noon as Float) as Float {
        var d = 90.0 - 15.0 * (h - noon);
        while (d < 0.0) { d += 360.0; }
        while (d >= 360.0) { d -= 360.0; }
        return d;
    }

    //! Clockwise arc from a to b (degrees), skipped when it would be empty.
    private static function ringArc(dc as Graphics.Dc, cx as Number, cy as Number, rr as Number, a as Float, b as Float) as Void {
        var ia = Math.round(a).toNumber() % 360;
        var ib = Math.round(b).toNumber() % 360;
        if (ia != ib) { dc.drawArc(cx, cy, rr, Graphics.ARC_CLOCKWISE, ia, ib); }
    }

    //! 24-hour sky ring at the dial's edge: a faint full track (dim gold day part, dim slate night part), the
    //! elapsed part of today's day or tonight's night drawn bright, ticks at sunrise and sunset, and the sun or
    //! tonight's moon riding the ring at the current time.
    private static function drawSkyRing(dc as Graphics.Dc, cx as Number, cy as Number, r as Number, wx as WeatherModel, pal as ThemePalette) as Void {
        var rr = (r * 975) / 1000;
        var thin = (r >= 180) ? 2 : 1;
        var bold = (r >= 180) ? 3 : 2;
        var dayDim = pal.isLight ? 0xE8D9A8 : (pal.isMip ? 0x555500 : 0x4A3A14);
        var nightDim = pal.isLight ? 0xCBD5E1 : (pal.isMip ? 0x555555 : 0x2A3444);
        var nightCol = pal.isLight ? 0x64748B : (pal.isMip ? 0x55AAFF : 0xC7D2E0);
        var sr = wx.sunriseHour;
        var ss = wx.sunsetHour;
        var noon = (sr + ss) / 2.0;
        var now = wx.nowHour;
        var aNow = skyDeg(now, noon);

        dc.setPenWidth(thin);
        if (wx.polar != 0) {
            dc.setColor((wx.polar == 1) ? dayDim : nightDim, Graphics.COLOR_TRANSPARENT);
            dc.drawCircle(cx, cy, rr);
        } else {
            var aRise = skyDeg(sr, noon);
            var aSet = skyDeg(ss, noon);
            dc.setColor(dayDim, Graphics.COLOR_TRANSPARENT);
            ringArc(dc, cx, cy, rr, aRise, aSet);
            dc.setColor(nightDim, Graphics.COLOR_TRANSPARENT);
            ringArc(dc, cx, cy, rr, aSet, aRise);

            // Elapsed part of the current day or night, bright (thin when the times are only a guess).
            dc.setPenWidth(wx.solarKnown ? bold : thin);
            dc.setColor(wx.isDaylight ? pal.solarArc : nightCol, Graphics.COLOR_TRANSPARENT);
            ringArc(dc, cx, cy, rr, wx.isDaylight ? aRise : aSet, aNow);

            // Horizon ticks at sunrise and sunset.
            dc.setPenWidth(1);
            dc.setColor(pal.tickMajor, Graphics.COLOR_TRANSPARENT);
            var t0 = (r * 950) / 1000;
            var t1 = (r * 995) / 1000;
            var ends = [aRise, aSet];
            for (var e = 0; e < 2; e++) {
                var ea = Math.toRadians(ends[e]);
                dc.drawLine(cx + Math.round(t0 * Math.cos(ea)).toNumber(), cy - Math.round(t0 * Math.sin(ea)).toNumber(),
                            cx + Math.round(t1 * Math.cos(ea)).toNumber(), cy - Math.round(t1 * Math.sin(ea)).toNumber());
            }
        }
        dc.setPenWidth(1);

        // The sun or the moon, kept fully on screen.
        var day = wx.isDaylight;
        var ext = day ? sunRays(r) : moonRadius(r);
        var ir = rr;
        if (ir > r - ext - 1) { ir = r - ext - 1; }
        var na = Math.toRadians(aNow);
        var bmp = skyBitmap(day);
        if (bmp != null) {
            // Realistic pre-rendered sun / phased moon, kept inside the screen by its disc radius.
            // Moon: whole disc on screen. Sun: disc on screen, outer ray tips may meet the bezel.
            var inset = day ? (bmp.getWidth() * 42) / 100 : bmp.getWidth() / 2 + 1;
            var cr = rr;
            if (cr > r - inset) { cr = r - inset; }
            var disc = day ? (bmp.getWidth() * 36) / 100 : bmp.getWidth() / 2;
            var bx = cx + Math.round(cr * Math.cos(na)).toNumber();
            var by = cy - Math.round(cr * Math.sin(na)).toNumber();
            dc.setColor(pal.bg, Graphics.COLOR_TRANSPARENT);
            if (!day) { dc.fillCircle(bx, by, disc + 2); }
            dc.drawBitmap(bx - bmp.getWidth() / 2, by - bmp.getHeight() / 2, bmp);
        } else {
            drawSkyBody(dc, cx + Math.round(ir * Math.cos(na)).toNumber(), cy - Math.round(ir * Math.sin(na)).toNumber(), r, day, pal);
        }
    }

    //! The hour numeral the sun or moon currently sits over (hidden while it passes), or 0.
    static function skyHiddenNumeral(wx as WeatherModel) as Number {
        if (wx.polar != 0 && false) { return 0; }
        var noon = (wx.sunriseHour + wx.sunsetHour) / 2.0;
        var a = skyDeg(wx.nowHour, noon);
        // numeral hr sits at 90 - 30 hr degrees
        var best = 0;
        for (var hr = 1; hr <= 12; hr++) {
            var na = 90.0 - hr * 30.0;
            var d = (a - na).abs();
            while (d > 360.0) { d -= 360.0; }
            if (d > 180.0) { d = 360.0 - d; }
            if (d < 9.0) { best = hr; }
        }
        return best;
    }

    //! The sun, or tonight's moon picked from 24 pre-rendered phases (tools/make_sky_icons.py).
    private static function skyBitmap(day as Boolean) {
        var key = day ? 100 : (Math.round(moonPhase(Time.now().value()) * 24.0).toNumber() % 24) + 200;
        var b = WeatherIcons.cache.get(key);
        if (b == null) {
            var ids = [Rez.Drawables.SkyMoon0, Rez.Drawables.SkyMoon1, Rez.Drawables.SkyMoon2, Rez.Drawables.SkyMoon3,
                       Rez.Drawables.SkyMoon4, Rez.Drawables.SkyMoon5, Rez.Drawables.SkyMoon6, Rez.Drawables.SkyMoon7,
                       Rez.Drawables.SkyMoon8, Rez.Drawables.SkyMoon9, Rez.Drawables.SkyMoon10, Rez.Drawables.SkyMoon11,
                       Rez.Drawables.SkyMoon12, Rez.Drawables.SkyMoon13, Rez.Drawables.SkyMoon14, Rez.Drawables.SkyMoon15,
                       Rez.Drawables.SkyMoon16, Rez.Drawables.SkyMoon17, Rez.Drawables.SkyMoon18, Rez.Drawables.SkyMoon19,
                       Rez.Drawables.SkyMoon20, Rez.Drawables.SkyMoon21, Rez.Drawables.SkyMoon22, Rez.Drawables.SkyMoon23];
            try {
                b = WatchUi.loadResource(day ? Rez.Drawables.SkySun : ids[key - 200]);
            } catch (e) {
                b = null;
            }
            if (b != null) { WeatherIcons.cache.put(key, b); }
        }
        return b;
    }

    private static function sunDisc(r as Number) as Number {
        var d = (r * 18) / 1000;
        return (d < 3) ? 3 : d;
    }

    private static function sunRays(r as Number) as Number {
        var e = (r * 32) / 1000;
        var m = sunDisc(r) + 3;
        return (e < m) ? m : e;
    }

    private static function moonRadius(r as Number) as Number {
        var m = (r * 30) / 1000;
        return (m < 6) ? 6 : m;
    }

    //! Small sun (disc + 8 rays) by day, tonight's phased moon by night, each on a dial-coloured halo.
    private static function drawSkyBody(dc as Graphics.Dc, px as Number, py as Number, r as Number, day as Boolean, pal as ThemePalette) as Void {
        if (day) {
            var disc = sunDisc(r);
            var r1 = sunRays(r);
            dc.setColor(pal.bg, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(px, py, r1 + 1);
            dc.setColor(pal.solarArc, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth((r >= 180) ? 2 : 1);
            var r0 = disc + 2;
            for (var k = 0; k < 8; k++) {
                var a = Math.toRadians(k * 45.0);
                var ca = Math.cos(a);
                var sa = Math.sin(a);
                dc.drawLine(px + Math.round(r0 * ca).toNumber(), py - Math.round(r0 * sa).toNumber(),
                            px + Math.round(r1 * ca).toNumber(), py - Math.round(r1 * sa).toNumber());
            }
            dc.setPenWidth(1);
            dc.fillCircle(px, py, disc);
        } else {
            var mr = moonRadius(r);
            dc.setColor(pal.bg, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(px, py, mr + 2);
            drawMoonPhase(dc, px, py, mr, pal);
        }
    }

    //! Moon phase 0..1 (0 = new, 0.5 = full) from the mean synodic month; good to about half a day.
    static function moonPhase(nowSec as Number) as Float {
        var days = (nowSec - 947182440).toFloat() / 86400.0;
        var f = days / 29.530588853;
        f = f - Math.floor(f);
        return f;
    }

    //! The moon as it looks tonight: dim disc, lit part bounded by the limb and the terminator ellipse
    //! (lit on the right while waxing, on the left while waning, as seen from the northern hemisphere).
    private static function drawMoonPhase(dc as Graphics.Dc, px as Number, py as Number, rad as Number, pal as ThemePalette) as Void {
        var lit = pal.isLight ? 0xB7860B : (pal.isMip ? 0xFFFFAA : 0xFFF4C4);
        var dark = pal.isLight ? 0xCBD5E1 : (pal.isMip ? 0x555555 : 0x3A4352);
        dc.setColor(dark, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(px, py, rad);
        var f = moonPhase(Time.now().value());
        var waxing = f < 0.5;
        var k = Math.cos(2.0 * Math.PI * f);
        var side = waxing ? 1.0 : -1.0;
        var pts = [] as Array<Graphics.Point2D>;
        var n = 10;
        for (var i = 0; i <= n; i++) {
            var t = Math.PI * (i.toFloat() / n - 0.5);
            pts.add([px + Math.round(side * rad * Math.cos(t)).toNumber(), py + Math.round(rad * Math.sin(t)).toNumber()] as Graphics.Point2D);
        }
        for (var i = n; i >= 0; i--) {
            var t = Math.PI * (i.toFloat() / n - 0.5);
            pts.add([px + Math.round(side * rad * k * Math.cos(t)).toNumber(), py + Math.round(rad * Math.sin(t)).toNumber()] as Graphics.Point2D);
        }
        if (f > 0.02 && f < 0.98) {
            dc.setColor(lit, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon(pts);
        }
    }

    //! One hour numeral (1..12) at 0.90R; 12, 3, 6 and 9 in the accent colour.
    static function drawNumeral(dc as Graphics.Dc, cx as Number, cy as Number, r as Number, hr as Number, pal as ThemePalette) as Void {
        var a = Math.toRadians(90.0 - hr * 30.0);
        var nr = (r * 90) / 100;
        var x = cx + Math.round(nr * Math.cos(a)).toNumber();
        var y = cy - Math.round(nr * Math.sin(a)).toNumber();
        dc.setColor((hr % 3 == 0) ? pal.accentPrimary : pal.tickMajor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, Graphics.FONT_XTINY, hr.toString(), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    //! Repaints the numeral nearest a seconds position (for the 1 Hz partial update, which clears a small box).
    static function drawNumeralNear(dc as Graphics.Dc, cx as Number, cy as Number, r as Number, sec as Number, pal as ThemePalette) as Void {
        var hr = ((sec + 2) / 5) % 12;
        if (hr == 0) { hr = 12; }
        if (hr != WeatherIcons.hiddenNumeral) { drawNumeral(dc, cx, cy, r, hr, pal); }
    }

    //! Largest system font whose height is at most maxH pixels (system font sizes differ a lot between watches).
    static function fontFor(dc as Graphics.Dc, maxH as Number) as Graphics.FontType {
        var fonts = [Graphics.FONT_LARGE, Graphics.FONT_MEDIUM, Graphics.FONT_SMALL, Graphics.FONT_TINY] as Array<Graphics.FontType>;
        for (var i = 0; i < fonts.size(); i++) {
            if (dc.getFontHeight(fonts[i]) <= maxH) { return fonts[i]; }
        }
        return Graphics.FONT_XTINY;
    }

    //! Largest of the candidate fonts whose cell height is at most maxH and in which `text` is at most maxW wide.
    static function fitFont(dc as Graphics.Dc, text as String, maxW as Number, maxH as Number, fonts as Array<Graphics.FontType>) as Graphics.FontType {
        for (var i = 0; i < fonts.size(); i++) {
            if (dc.getFontHeight(fonts[i]) <= maxH && dc.getTextWidthInPixels(text, fonts[i]) <= maxW) { return fonts[i]; }
        }
        return fonts[fonts.size() - 1];
    }

    //! Visible digit height of a font (number fonts carry large empty margins above and below the digits).
    static function digitHeight(font as Graphics.FontType) as Number {
        return (Graphics.getFontAscent(font) * 70) / 100;
    }

    //! Width of text drawn with tightened spacing (numeric fonts carry wide side bearings).
    static function tightWidth(dc as Graphics.Dc, text as String, font as Graphics.FontType) as Number {
        var w = 0;
        for (var i = 0; i < text.length(); i++) {
            w += (dc.getTextWidthInPixels(text.substring(i, i + 1), font) * 84) / 100;
        }
        return w;
    }

    //! Draws text one character at a time with tightened spacing, starting at xLeft; returns the width used.
    static function drawTight(dc as Graphics.Dc, xLeft as Number, y as Number, font as Graphics.FontType, text as String) as Number {
        var x = xLeft;
        for (var i = 0; i < text.length(); i++) {
            var ch = text.substring(i, i + 1);
            var cw = dc.getTextWidthInPixels(ch, font);
            var adv = (cw * 84) / 100;
            dc.drawText(x + adv / 2, y, font, ch, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            x += adv;
        }
        return x - xLeft;
    }

    //! Largest numeric font whose digits are at most maxDigit tall and in which `text` is at most maxW wide.
    static function numberFont(dc as Graphics.Dc, text as String, maxDigit as Number, maxW as Number) as Graphics.FontType {
        var fonts = [Graphics.FONT_NUMBER_MEDIUM, Graphics.FONT_NUMBER_MILD, Graphics.FONT_LARGE, Graphics.FONT_MEDIUM,
                     Graphics.FONT_SMALL, Graphics.FONT_TINY] as Array<Graphics.FontType>;
        for (var i = 0; i < fonts.size(); i++) {
            if (digitHeight(fonts[i]) <= maxDigit && tightWidth(dc, text, fonts[i]) <= maxW) { return fonts[i]; }
        }
        return Graphics.FONT_TINY;
    }

    //! Grid unit for data glyphs (13u box): 13 px on 260 px screens, 26 px on 454 px screens.
    static function glyphUnit(r as Number) as Number {
        var u = (r + 50) / 100;
        return (u < 1) ? 1 : u;
    }

    //! One configurable field: glyph centred at (gx, y), value to its right, in the slot's size, weight and colour.
    //! Returns the field's gauge ratio (for the arc slots), or -1.
    private static function drawSlot(dc as Graphics.Dc, slot as Number, gx as Number, y as Number, r as Number,
            tel as TelemetryModel, wx as WeatherModel, pal as ThemePalette, opts as StratosRenderOpts) as Float {
        var type = opts.fieldType[slot];
        if (type <= 0 || type >= FieldData.COUNT) { return -1.0; }
        var fd = opts.fd;
        fd.compute(type, tel, wx, pal, opts);
        var size = opts.fieldSize[slot];
        var custom = opts.fieldColor[slot];
        var maxH = (size == 0) ? (r * 15) / 100 : ((size == 2) ? (r * 29) / 100 : (r * 23) / 100);
        if (slot >= 5 && size == 2) { maxH = (r * 23) / 100; }
        var font = fontFor(dc, maxH);
        var u = glyphUnit(r);
        if (size == 2 || (size == 1 && u >= 2)) { u += 1; }
        // Never taller than the row pitch (0.22R), so stacked fields cannot touch.
        var uMax = (r * 20) / 1300;
        if (uMax < 1) { uMax = 1; }
        if (u > uMax) { u = uMax; }
        var iconCol = (custom >= 0) ? custom : ((fd.state >= 0) ? fd.state : pal.textSecondary);
        var valCol = (custom >= 0) ? custom : ((fd.state >= 0 && fd.state != pal.accentGood && fd.state != pal.accentPrimary) ? fd.state : pal.textPrimary);
        var accent = (custom >= 0) ? custom : ((fd.state >= 0) ? fd.state : pal.accentPrimary);
        if (type == 14 || type == 15) { accent = (fd.state >= 0) ? fd.state : pal.accentGood; }
        if (type == 24 || type == 27) { accent = (custom >= 0) ? custom : pal.solarArc; }
        var bg = pal.isMip ? pal.bg : pal.dialInner;
        var gap = (r * 3) / 100;
        if (gap < 3) { gap = 3; }

        // Keep long values clear of the time box (upper-left slot) and of the dial edge (all others):
        // the whole field slides left by any overflow.
        var maxRight = 0;
        if (slot == 5) {
            maxRight = opts.cx - (r * 39) / 100;
        } else {
            var dy = (y - opts.cy).toFloat();
            var edge = (r * 70) / 100;
            maxRight = opts.cx + Math.sqrt(edge * edge - dy * dy).toNumber();
        }
        // A value too wide for its place first drops to a smaller font, then the whole field slides left.
        var steps = [Graphics.FONT_LARGE, Graphics.FONT_MEDIUM, Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY] as Array<Graphics.FontType>;
        var si = 0;
        while (si < steps.size() - 1 && steps[si] != font) { si++; }
        var tw = 0;
        var over = 0;
        while (true) {
            tw = dc.getTextWidthInPixels(fd.text, font) + (opts.fieldBold[slot] ? 1 : 0);
            if (fd.trend != 99) { tw += 13 * u; }
            over = gx + (13 * u) / 2 + gap + tw - maxRight;
            if (over <= 0 || si >= steps.size() - 1) { break; }
            si++;
            font = steps[si];
        }
        if (over > 0) { gx -= over; }

        VectorIcons.dataGlyph(dc, type, gx, y, u, iconCol, accent, bg, fd.extra);
        var tx = gx + (13 * u) / 2 + gap;
        dc.setColor(valCol, Graphics.COLOR_TRANSPARENT);
        dc.drawText(tx, y, font, fd.text, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        if (opts.fieldBold[slot]) {
            // Bold: the same text again one pixel to the right (system fonts have no bold face).
            dc.drawText(tx + 1, y, font, fd.text, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        }
        if (fd.trend != 99) {
            VectorIcons.trend(dc, tx + tw - (13 * u) / 2, y, u, fd.trend, (fd.state >= 0) ? fd.state : ((custom >= 0) ? custom : pal.textSecondary));
        }
        return fd.ratio;
    }

    //! Upper-left and upper-right arc gauges (0.78R, thick, rounded, filling upward), each with a configurable field.
    private static function drawCornerBatteryArcs(
        dc as Graphics.Dc,
        cx as Number,
        cy as Number,
        r as Number,
        tel as TelemetryModel,
        pal as ThemePalette,
        wx as WeatherModel,
        opts as StratosRenderOpts
    ) as Void {
        var arcR = (r * 78) / 100;
        var penW = (r * 5) / 100;
        if (penW < 6) { penW = 6; }
        var track = pal.isLight ? 0xCBD5E1 : (pal.isMip ? 0x555555 : 0x1E2633);
        var bg = pal.isMip ? pal.bg : pal.dialInner;
        // Left gauge runs 162 -> 122 deg (clockwise), right 18 -> 58 deg (counter-clockwise): both fill upward.
        var lowEnd = [162, 18];
        var highEnd = [122, 58];
        var gxs = [cx - (r * 60) / 100, cx + (r * 46) / 100];
        var gy = cy - (r * 34) / 100;
        for (var k = 0; k < 2; k++) {
            var slot = 5 + k;
            if (opts.fieldType[slot] <= 0) { continue; }
            dc.setPenWidth(1);
            var ratio = drawSlot(dc, slot, gxs[k], gy, r, tel, wx, pal, opts);
            var dir = (k == 0) ? Graphics.ARC_CLOCKWISE : Graphics.ARC_COUNTER_CLOCKWISE;
            dc.setColor(track, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(penW);
            dc.drawArc(cx, cy, arcR, dir, lowEnd[k], highEnd[k]);
            dc.setPenWidth(1);
            capAt(dc, cx, cy, arcR, lowEnd[k].toFloat(), penW / 2);
            capAt(dc, cx, cy, arcR, highEnd[k].toFloat(), penW / 2);
            if (ratio > 0.0) {
                var custom = opts.fieldColor[slot];
                var type = opts.fieldType[slot];
                var col = pal.accentPrimary;
                if (custom >= 0) { col = custom; }
                else if (opts.fd.state >= 0) { col = opts.fd.state; }
                else if (type == 14 || type == 15) { col = pal.accentGood; }
                var sign = (k == 0) ? -1.0 : 1.0;
                var endDeg = lowEnd[k].toFloat() + sign * ratio * 40.0;
                dc.setColor(col, Graphics.COLOR_TRANSPARENT);
                if (ratio >= 0.03) {
                    dc.setPenWidth(penW);
                    dc.drawArc(cx, cy, arcR, dir, lowEnd[k], Math.round(endDeg).toNumber());
                    dc.setPenWidth(1);
                }
                capAt(dc, cx, cy, arcR, lowEnd[k].toFloat(), penW / 2);
                // End dot with a thin dial-coloured ring, like the solar pip.
                var dotR = (penW * 3) / 4;
                dc.setColor(bg, Graphics.COLOR_TRANSPARENT);
                capAt(dc, cx, cy, arcR, endDeg, dotR + 1);
                dc.setColor(col, Graphics.COLOR_TRANSPARENT);
                capAt(dc, cx, cy, arcR, endDeg, dotR);
            }
        }
    }

    //! Filled circle of radius rad on the circle of radius arcR at angle deg (Garmin degrees, 0 = 3 o'clock, CCW).
    private static function capAt(dc as Graphics.Dc, cx as Number, cy as Number, arcR as Number, deg as Float, rad as Number) as Void {
        var a = Math.toRadians(deg);
        dc.fillCircle(cx + Math.round(arcR * Math.cos(a)).toNumber(), cy - Math.round(arcR * Math.sin(a)).toNumber(), rad);
    }

    //! Draws machined avionics split-bracket digital chrono bridge + tracked weekday date.
    private static function drawTopChronoBridge(
        dc as Graphics.Dc,
        cx as Number,
        cy as Number,
        r as Number,
        nowInfo as Gregorian.Info,
        pal as ThemePalette,
        tel as TelemetryModel,
        wx as WeatherModel,
        opts as StratosRenderOpts
    ) as Void {
        var dayNames = ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"];
        var monthNames = ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"];
        var dowIdx = ((nowInfo.day_of_week as Number) - 1) % 7;
        var monIdx = ((nowInfo.month as Number) - 1) % 12;
        var dateStr = dayNames[dowIdx] + " " + nowInfo.day.format("%02d") + " " + monthNames[monIdx];

        dc.setColor(pal.accentPrimary, Graphics.COLOR_TRANSPARENT);
        var dateFont = fitFont(dc, dateStr, (r * 66) / 100, (r * 17) / 100, [Graphics.FONT_TINY, Graphics.FONT_XTINY] as Array<Graphics.FontType>);
        dc.drawText(cx, cy - (r * 735) / 1000, dateFont, dateStr, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        var is24Hour = opts.is24Hour;
        if (opts.fieldType[7] != 0) {
            var dispH = is24Hour ? nowInfo.hour : (nowInfo.hour % 12 == 0 ? 12 : nowInfo.hour % 12);
            var hh = dispH.format("%02d");
            var mm = nowInfo.min.format("%02d");
            var boxW = (r * 74) / 100;
            var boxH = (r * 32) / 100;
            var boxX = cx - (boxW / 2);
            var boxY = cy - (r * 64) / 100;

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

            if (opts.fieldType[7] > 0) {
                drawBoxField(dc, cx, boxY + boxH / 2, r, tel, wx, pal, opts);
                return;
            }
            // Big numeric digits, hours and minutes set either side of a drawn colon (tight, font-independent).
            var colonGap = (r * 4) / 100;
            if (colonGap < 4) { colonGap = 4; }
            var timeFont = numberFont(dc, "00", (r * 27) / 100, (boxW - 2 * colonGap - (r * 4) / 100) / 2);
            var yc = boxY + (boxH / 2);
            dc.setColor(pal.textPrimary, Graphics.COLOR_TRANSPARENT);
            var hw = tightWidth(dc, hh, timeFont);
            drawTight(dc, cx - colonGap - hw, yc, timeFont, hh);
            drawTight(dc, cx + colonGap, yc, timeFont, mm);
            if (r >= 180) {
                // AMOLED number fonts are thin: a second pass one pixel over gives a heavier stroke.
                drawTight(dc, cx - colonGap - hw + 1, yc, timeFont, hh);
                drawTight(dc, cx + colonGap + 1, yc, timeFont, mm);
            }
            var dot = (r * 3) / 100;
            if (dot < 2) { dot = 2; }
            var dh = digitHeight(timeFont);
            dc.fillRectangle(cx - dot / 2, yc - dh / 4 - dot / 2, dot, dot);
            dc.fillRectangle(cx - dot / 2, yc + dh / 4 - dot / 2, dot, dot);
        }
    }

    //! The top box showing a data field instead of the time: glyph + value centred, as large as the box allows.
    private static function drawBoxField(dc as Graphics.Dc, cx as Number, yc as Number, r as Number,
            tel as TelemetryModel, wx as WeatherModel, pal as ThemePalette, opts as StratosRenderOpts) as Void {
        var boxW = (r * 74) / 100;
        var type = opts.fieldType[7];
        if (type >= FieldData.COUNT) { return; }
        var fd = opts.fd;
        fd.compute(type, tel, wx, pal, opts);
        var size = opts.fieldSize[7];
        var custom = opts.fieldColor[7];
        var maxH = (size == 0) ? (r * 17) / 100 : ((size == 2) ? (r * 30) / 100 : (r * 24) / 100);
        var u = glyphUnit(r) + ((size == 0) ? 0 : 1);
        var gw = 13 * u;
        var gap = (r * 3) / 100;
        if (gap < 3) { gap = 3; }
        var avail = boxW - (r * 6) / 100 - gw - gap;
        var steps = [Graphics.FONT_NUMBER_MEDIUM, Graphics.FONT_LARGE, Graphics.FONT_MEDIUM, Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY] as Array<Graphics.FontType>;
        var font = Graphics.FONT_XTINY;
        var tw = 0;
        for (var i = 0; i < steps.size(); i++) {
            var f = steps[i];
            // Number fonts only carry digits: use them only for purely numeric values.
            if (i == 0 && !isNumeric(fd.text)) { continue; }
            if (dc.getFontHeight(f) > maxH && i < steps.size() - 1) { continue; }
            var w = dc.getTextWidthInPixels(fd.text, f) + (opts.fieldBold[7] ? 1 : 0);
            if (w <= avail || i == steps.size() - 1) { font = f; tw = w; break; }
        }
        if (fd.trend != 99) { tw += 13 * u; }
        var total = gw + gap + tw;
        var gx = cx - total / 2 + gw / 2;
        var iconCol = (custom >= 0) ? custom : ((fd.state >= 0) ? fd.state : pal.textSecondary);
        var valCol = (custom >= 0) ? custom : ((fd.state >= 0 && fd.state != pal.accentGood && fd.state != pal.accentPrimary) ? fd.state : pal.textPrimary);
        var accent = (custom >= 0) ? custom : ((fd.state >= 0) ? fd.state : pal.accentPrimary);
        if (type == 24 || type == 27) { accent = (custom >= 0) ? custom : pal.solarArc; }
        VectorIcons.dataGlyph(dc, type, gx, yc, u, iconCol, accent, pal.panelBg, fd.extra);
        var tx = gx + gw / 2 + gap;
        dc.setColor(valCol, Graphics.COLOR_TRANSPARENT);
        dc.drawText(tx, yc, font, fd.text, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        if (opts.fieldBold[7]) {
            dc.drawText(tx + 1, yc, font, fd.text, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        }
        if (fd.trend != 99) {
            VectorIcons.trend(dc, tx + tw - (13 * u) / 2, yc, u, fd.trend, (fd.state >= 0) ? fd.state : ((custom >= 0) ? custom : pal.textSecondary));
        }
    }

    private static function isNumeric(s as String) as Boolean {
        var a = s.toCharArray();
        for (var i = 0; i < a.size(); i++) {
            var c = a[i];
            if (!((c >= '0' && c <= '9') || c == '.' || c == '-' || c == ':')) { return false; }
        }
        return a.size() > 0;
    }

    //! Left stage: weather icon + big temperature at -0.12R, one configurable field at +0.10R.
    private static function drawCurrentWeatherStage(
        dc as Graphics.Dc,
        cx as Number,
        cy as Number,
        r as Number,
        weather as WeatherModel,
        pal as ThemePalette,
        tel as TelemetryModel,
        opts as StratosRenderOpts
    ) as Void {
        var row1Y = cy - (r * 12) / 100;
        var row2Y = cy + (r * 10) / 100;

        if (!weather.hasData) {
            // Say why, in two short lines, instead of leaving the stage blank.
            var msg = (weather.statusText != null) ? (weather.statusText as String) : "NO WEATHER";
            var l1 = msg;
            var l2 = "";
            var sp = msg.find(" ");
            if (sp != null && msg.length() > 10) {
                var best = sp as Number;
                var half = msg.length() / 2;
                for (var k = 0; k < msg.length(); k++) {
                    if (msg.substring(k, k + 1).equals(" ") && (k - half).abs() < (best - half).abs()) { best = k; }
                }
                l1 = msg.substring(0, best);
                l2 = msg.substring(best + 1, msg.length());
            }
            var mx = cx - (r * 43) / 100;
            dc.setColor(pal.textSecondary, Graphics.COLOR_TRANSPARENT);
            dc.drawText(mx, row1Y - (r * 5) / 100, Graphics.FONT_XTINY, l1, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            if (l2.length() > 0) {
                dc.drawText(mx, row1Y + (r * 6) / 100, Graphics.FONT_XTINY, l2, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            }
        } else {
            // Icon (pre-rendered bitmap) + big numeric temperature with a drawn degree ring.
            var iconX = cx - (r * 52) / 100;
            var iw = WeatherIcons.draw(dc, weather.condition, iconX, row1Y, weather.isDaylight, true, pal.isLight);
            if (iw == 0) { iw = (r * 28) / 100; }
            var t = TelemetryModel.formatTemp(weather.currentTempC, opts.tempUnitMode);
            t = t.substring(0, t.length() - 1);
            var tx = iconX + iw / 2 + (r * 3) / 100;
            var ring = (r * 25) / 1000;
            if (ring < 2) { ring = 2; }
            var maxW = (cx - (r * 8) / 100) - tx - 3 * ring;
            var tf = numberFont(dc, t, (r * 21) / 100, maxW);
            dc.setColor(pal.textPrimary, Graphics.COLOR_TRANSPARENT);
            var tw = drawTight(dc, tx, row1Y, tf, t);
            var dh = digitHeight(tf);
            dc.setPenWidth((r >= 180) ? 3 : 2);
            dc.drawCircle(tx + tw + ring + 2, row1Y - dh / 2 + ring, ring);
            dc.setPenWidth(1);
        }

        // Configurable field (default: wind)
        drawSlot(dc, 3, cx - (r * 60) / 100, row2Y, r, tel, weather, pal, opts);
    }

    //! Grid unit for the main weather icon (26 px on 260 px screens, 52 px on 454 px screens).
    static function heroUnit(r as Number) as Number {
        var u = r / 55;
        return (u < 2) ? 2 : u;
    }

    //! Right stage: two configurable fields (defaults: heart rate, steps), glyphs centred at +0.33R.
    private static function drawTelemetryStage(
        dc as Graphics.Dc,
        cx as Number,
        cy as Number,
        r as Number,
        tel as TelemetryModel,
        pal as ThemePalette,
        wx as WeatherModel,
        opts as StratosRenderOpts
    ) as Void {
        var gx = cx + (r * 33) / 100;
        drawSlot(dc, 0, gx, cy - (r * 12) / 100, r, tel, wx, pal, opts);
        drawSlot(dc, 1, gx, cy + (r * 10) / 100, r, tel, wx, pal, opts);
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
        var tempFont = fitFont(dc, "-00°", (r * 27) / 100, (r * 21) / 100,
            [Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY] as Array<Graphics.FontType>);
        var hourFont = fitFont(dc, "00h", (r * 20) / 100, (r * 13) / 100,
            [Graphics.FONT_TINY, Graphics.FONT_XTINY] as Array<Graphics.FontType>);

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

            // Lanes are stacked from the coloured rim inward, each sized by what it actually draws (its extent
            // along this sector's radial direction), so hour tag, icon and temperature never touch on any screen.
            var gap = r / 45;
            if (gap < 2) { gap = 2; }
            var ac = cosC.abs();
            var asn = sinC.abs();
            var hourStr = WeatherModel.formatHourTag(sec.hour24);
            var hourHalf = radialHalf(dc.getTextWidthInPixels(hourStr, hourFont), digitHeight(hourFont), ac, asn);
            var hourR = (r * 75) / 100 - gap - hourHalf;
            dc.setColor(isAlert ? pal.accentAlert : pal.textSecondary, Graphics.COLOR_TRANSPARENT);
            drawDigitsAt(dc, cx + Math.round(hourR * cosC).toNumber(), cy - Math.round(hourR * sinC).toNumber(), hourFont, hourStr);

            if (sec.valid) {
                var isDay = isDayHour(sec.hour24, weather);
                var bmp = WeatherIcons.bitmap(WeatherIcons.kindFor(sec.condition, isDay), false, pal.isLight);
                var iw = (bmp != null) ? bmp.getWidth() : (r * 15) / 100;
                var ih = (bmp != null) ? bmp.getHeight() : (r * 12) / 100;
                var iconHalf = radialHalf(iw, ih, ac, asn);
                var iconR = hourR - hourHalf - gap - iconHalf;
                var ix = cx + Math.round(iconR * cosC).toNumber();
                var iy = cy - Math.round(iconR * sinC).toNumber();
                if (bmp != null) { dc.drawBitmap(ix - iw / 2, iy - ih / 2, bmp); }

                var tStr = TelemetryModel.formatTemp(sec.tempC, tempUnitMode);
                var tHalf = radialHalf(dc.getTextWidthInPixels(tStr, tempFont), digitHeight(tempFont), ac, asn);
                var tR = iconR - iconHalf - gap - tHalf;
                var minT = (r * 24) / 100 + tHalf;
                if (tR < minT) { tR = minT; }
                dc.setColor(pal.textPrimary, Graphics.COLOR_TRANSPARENT);
                drawDigitsAt(dc, cx + Math.round(tR * cosC).toNumber(), cy - Math.round(tR * sinC).toNumber(), tempFont, tStr);

                // Precip % only when it matters and there is room above the inner rain bar.
                if (sec.precipChance >= 30) {
                    var pStr = sec.precipChance.toString() + "%";
                    var pHalf = radialHalf(dc.getTextWidthInPixels(pStr, Graphics.FONT_XTINY), digitHeight(Graphics.FONT_XTINY), ac, asn);
                    var pR = tR - tHalf - gap - pHalf;
                    if (pR - pHalf >= (r * 27) / 100) {
                        dc.setColor(isAlert ? pal.accentAlert : pal.accentPrimary, Graphics.COLOR_TRANSPARENT);
                        drawDigitsAt(dc, cx + Math.round(pR * cosC).toNumber(), cy - Math.round(pR * sinC).toNumber(), Graphics.FONT_XTINY, pStr);
                    }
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

    //! Half the extent of a w x h box along a direction with |cos| = ac, |sin| = as.
    private static function radialHalf(w as Number, h as Number, ac as Float, asn as Float) as Number {
        // Elliptical estimate: glyphs and icons are rounded, so their empty box corners may overlap.
        var a = w * ac;
        var b = h * asn;
        return Math.round(Math.sqrt(a * a + b * b) / 2.0).toNumber();
    }

    //! Draws text so that its digits (not the font cell) are centred on (x, y).
    private static function drawDigitsAt(dc as Graphics.Dc, x as Number, y as Number, font as Graphics.FontType, text as String) as Void {
        var asc = Graphics.getFontAscent(font);
        var off = asc - digitHeight(font) / 2 - dc.getFontHeight(font) / 2;
        dc.drawText(x, y - off, font, text, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    //! Day or night for a forecast hour, from the real sunrise / sunset when known.
    private static function isDayHour(hour24 as Number, weather as WeatherModel) as Boolean {
        var h = hour24.toFloat() + 0.5;
        return h >= weather.sunriseHour && h <= weather.sunsetHour;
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
        if (hw < 4.0) { hw = 4.0; }

        var ux = Math.cos(angleRad);
        var uy = -Math.sin(angleRad);
        var rx = -uy;
        var ry = ux;

        var baseD = r * 0.08;
        var shD = len * 0.85;
        var railStroke = (r >= 180) ? 4 : 2;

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

        // Openwork rails: a dark casing first (contrast in any light, over any background), then the light rail.
        var casing = pal.isLight ? 0xFFFFFF : 0x000000;
        var pts = [pBLeftX, pBLeftY, pSLeftX, pSLeftY, pBLeftX, pBLeftY, pBRightX, pBRightY,
                   pBRightX, pBRightY, pSRightX, pSRightY, pSLeftX, pSLeftY, pTipX, pTipY, pSRightX, pSRightY, pTipX, pTipY];
        dc.setColor(casing, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(railStroke + ((r >= 180) ? 4 : 2));
        for (var q = 0; q < pts.size(); q += 4) {
            dc.drawLine(pts[q], pts[q + 1], pts[q + 2], pts[q + 3]);
        }
        dc.setColor(pal.handLight, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(railStroke);
        for (var q = 0; q < pts.size(); q += 4) {
            dc.drawLine(pts[q], pts[q + 1], pts[q + 2], pts[q + 3]);
        }
        dc.setPenWidth(1);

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

        // Dim lume spearhead as an outline only (AMOLED burn-in rule: no filled areas in low power)
        var skx = cx + Math.round(skEnd * ux).toNumber();
        var sky = cy + Math.round(skEnd * uy).toNumber();
        dc.setColor(tipCol, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(1);
        dc.drawLine(skx, sky, lx, ly);
        dc.drawLine(skx, sky, rxp, ryp);
        dc.drawLine(skx, sky, tx, ty);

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
