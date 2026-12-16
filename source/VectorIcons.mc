import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;

//! Icon system for Stratos Chrono.
//! Every glyph is drawn on a 13 x 13 unit grid; one unit (u) is a whole number of pixels, so shapes land on the
//! pixel grid at every size. Strokes are exactly 1u; where two shapes meet they are separated by a 1u gap of
//! background. Glyph bodies are neutral; colour is used once per icon and only where it means something
//! (sun gold, precipitation blue, lightning amber, alert states).
module Ico {
    var dc = null;
    var ox = 0.0;
    var oy = 0.0;
    var u = 1;
    var bg = 0x000000;

    //! Starts a glyph centred at (cx, cy) with unit size un.
    function begin(d, cx, cy, un) {
        dc = d;
        u = (un < 1) ? 1 : un;
        ox = cx - (13 * u) / 2.0;
        oy = cy - (13 * u) / 2.0;
    }

    function px(x) { return Math.round(ox + x * u).toNumber(); }
    function py(y) { return Math.round(oy + y * u).toNumber(); }
    function len(v) { var n = Math.round(v * u).toNumber(); return (n < 1) ? 1 : n; }

    function col(c) { dc.setColor(c, Graphics.COLOR_TRANSPARENT); }
    function rect(x, y, w, h) { dc.fillRectangle(px(x), py(y), len(w), len(h)); }
    function rrect(x, y, w, h, rad) {
        var rr = Math.round(rad * u).toNumber();
        if (rr < 1) { dc.fillRectangle(px(x), py(y), len(w), len(h)); return; }
        dc.fillRoundedRectangle(px(x), py(y), len(w), len(h), rr);
    }
    function circ(x, y, rad) {
        var rr = Math.round(rad * u).toNumber();
        dc.fillCircle(px(x), py(y), (rr < 1) ? 1 : rr);
    }
    function poly(pts) {
        var out = [];
        for (var i = 0; i < pts.size(); i++) { out.add([px(pts[i][0]), py(pts[i][1])]); }
        dc.fillPolygon(out);
    }
    //! A straight stroke w units wide from (x1, y1) to (x2, y2), as a filled quad.
    function line(x1, y1, x2, y2, w) {
        var dx = x2 - x1; var dy = y2 - y1;
        var l = Math.sqrt(dx * dx + dy * dy);
        if (l <= 0) { return; }
        var nx = -dy / l * w / 2.0; var ny = dx / l * w / 2.0;
        poly([[x1 + nx, y1 + ny], [x2 + nx, y2 + ny], [x2 - nx, y2 - ny], [x1 - nx, y1 - ny]]);
    }
    //! A 1u ring arc (degrees, Garmin convention: 0 = 3 o'clock, counter-clockwise positive).
    function arc(x, y, rad, a0, a1, dir) {
        dc.setPenWidth(u);
        dc.drawArc(px(x), py(y), Math.round(rad * u).toNumber(), dir, a0, a1);
        dc.setPenWidth(1);
    }
}

class VectorIcons {

    //! Weather kind for any Garmin (or Open-Meteo mapped) condition code.
    //! 0 clear, 1 partly cloudy, 2 cloudy, 3 rain, 4 heavy rain, 5 storm, 6 snow, 7 fog, 8 wind, 9 unknown.
    static function kind(cond as Number) as Number {
        switch (cond) {
            case 0: case 40: case 23: return 0;
            case 1: case 22: case 52: return 1;
            case 2: case 20: return 2;
            case 3: case 11: case 13: case 14: case 24: case 25: case 27: case 31: case 45: case 49: return 3;
            case 15: case 26: return 4;
            case 6: case 12: case 28: case 32: case 36: case 41: case 42: return 5;
            case 4: case 7: case 10: case 16: case 17: case 18: case 19: case 21: case 34:
            case 43: case 44: case 46: case 47: case 48: case 50: case 51: return 6;
            case 8: case 9: case 29: case 30: case 33: case 35: case 37: case 38: case 39: return 7;
            case 5: return 8;
        }
        return 9;
    }

    //! Draws a condition glyph centred at (cx, cy) with grid unit u. bg is the colour behind the icon (for gaps).
    static function drawWeatherIcon(
        dc as Graphics.Dc,
        cond as Number,
        cx as Number,
        cy as Number,
        u as Number,
        isDay as Boolean,
        pal as ThemePalette,
        bg as Number,
        ink as Number
    ) as Void {
        Ico.begin(dc, cx, cy, u);
        var k = kind(cond);
        if (k == 0) {
            if (isDay) { sun(pal.solarArc, 1.0, 6.5, 6.5, true); } else { moon(ink, bg); }
        } else if (k == 1) {
            if (isDay) {
                sun(pal.solarArc, 0.7, 4.5, 4.5, false);
            } else {
                Ico.col(ink);
                Ico.circ(4.5, 4.5, 3.2);
                Ico.col(bg);
                Ico.circ(6.2, 3.2, 2.6);
            }
            cloud(1.5, 0.5, ink, bg, true);
        } else if (k == 2 || k == 9) {
            cloud(0.0, 0.0, ink, bg, false);
        } else if (k == 3 || k == 4) {
            cloud(0.0, -2.5, ink, bg, false);
            Ico.col(pal.precipColor);
            var l = (k == 4) ? 3.0 : 2.5;
            var y0 = (k == 4) ? 9.0 : 9.5;
            var xs = [4.2, 7.0, 9.8];
            for (var i = 0; i < 3; i++) { Ico.line(xs[i], y0, xs[i] - 0.8, y0 + l, 1.0); }
        } else if (k == 5) {
            cloud(0.0, -2.5, ink, bg, false);
            // 1u background halo so the bolt separates from the cloud
            Ico.col(bg);
            Ico.poly([[7.9, 6.0], [3.0, 10.9], [5.4, 10.9], [4.6, 13.5], [10.5, 8.5], [8.2, 8.5]]);
            Ico.col(pal.accentSecondary);
            Ico.poly([[7.5, 7.0], [4.5, 10.2], [6.3, 10.2], [5.3, 12.8], [9.0, 9.2], [7.0, 9.2]]);
        } else if (k == 6) {
            cloud(0.0, -2.5, ink, bg, false);
            Ico.col(pal.precipColor);
            var fx = [3.8, 6.5, 9.2];
            var fy = [10.8, 12.0, 10.8];
            for (var i = 0; i < 3; i++) {
                if (Ico.u >= 2) {
                    Ico.rect(fx[i] - 1.5, fy[i] - 0.5, 3.0, 1.0);
                    Ico.rect(fx[i] - 0.5, fy[i] - 1.5, 1.0, 3.0);
                } else {
                    dc.fillRectangle(Ico.px(fx[i]) - 1, Ico.py(fy[i]) - 1, 2, 2);
                }
            }
        } else if (k == 7) {
            Ico.col(ink);
            Ico.rrect(3.0, 3.0, 9.0, 1.0, 0.5);
            Ico.rrect(1.0, 6.0, 11.0, 1.0, 0.5);
            Ico.rrect(2.0, 9.0, 8.0, 1.0, 0.5);
        } else {
            wind(ink);
        }
    }

    //! Sun: disc with 8 rays, scaled by s around (x, y). full = all rays, else only the rays clear of a cloud.
    private static function sun(c as Number, s as Float, x as Float, y as Float, full as Boolean) as Void {
        Ico.col(c);
        Ico.circ(x, y, 2.5 * s);
        for (var i = 0; i < 8; i++) {
            var a = Math.toRadians(i * 45.0);
            var dx = Math.cos(a);
            var dy = -Math.sin(a);
            if (!full && !(dx < -0.1 || dy < -0.1)) { continue; }
            var r0 = ((i % 2 == 0) ? 4.0 : 4.1) * s;
            var r1 = ((i % 2 == 0) ? 5.9 : 5.6) * s;
            Ico.line(x + dx * r0, y + dy * r0, x + dx * r1, y + dy * r1, 1.0);
        }
    }

    //! Crescent moon: a disc with an offset disc of background removed.
    private static function moon(c as Number, bg as Number) as Void {
        Ico.col(c);
        Ico.circ(6.5, 6.5, 5.0);
        Ico.col(bg);
        Ico.circ(9.0, 4.5, 4.0);
    }

    //! Cloud silhouette (base + two lobes), shifted by (dx, dy). halo = draw a 1u background outline first.
    private static function cloud(dx as Float, dy as Float, c as Number, bg as Number, halo as Boolean) as Void {
        if (halo) {
            Ico.col(bg);
            Ico.rrect(0.5 + dx, 6.0 + dy, 12.0, 6.0, 3.0);
            Ico.circ(4.5 + dx, 7.5 + dy, 3.5);
            Ico.circ(7.8 + dx, 6.0 + dy, 4.3);
        }
        Ico.col(c);
        Ico.rrect(1.5 + dx, 7.0 + dy, 10.0, 4.0, 2.0);
        Ico.circ(4.5 + dx, 7.5 + dy, 2.5);
        Ico.circ(7.8 + dx, 6.0 + dy, 3.3);
    }

    private static function wind(c as Number) as Void {
        Ico.col(c);
        Ico.rrect(1.0, 4.0, 8.0, 1.0, 0.5);
        Ico.arc(9.0, 2.5, 1.5, 270, 90, Graphics.ARC_COUNTER_CLOCKWISE);
        Ico.rrect(1.0, 7.0, 10.5, 1.0, 0.5);
        Ico.rrect(1.0, 10.0, 6.0, 1.0, 0.5);
        Ico.arc(7.0, 11.5, 1.5, 90, 270, Graphics.ARC_CLOCKWISE);
    }

    // ---- data glyphs ------------------------------------------------------------------------

    static function heart(dc as Graphics.Dc, cx as Number, cy as Number, u as Number, c as Number) as Void {
        Ico.begin(dc, cx, cy, u);
        Ico.col(c);
        Ico.circ(4.3, 5.0, 2.7);
        Ico.circ(8.7, 5.0, 2.7);
        Ico.poly([[1.65, 5.9], [11.35, 5.9], [6.5, 11.6]]);
    }

    static function steps(dc as Graphics.Dc, cx as Number, cy as Number, u as Number, c as Number) as Void {
        Ico.begin(dc, cx, cy, u);
        Ico.col(c);
        Ico.rrect(1.5, 0.5, 3.5, 5.5, 1.75);
        Ico.rrect(1.7, 7.0, 3.0, 2.5, 1.2);
        Ico.rrect(7.5, 2.5, 3.5, 5.5, 1.75);
        Ico.rrect(7.7, 9.0, 3.0, 2.5, 1.2);
    }

    //! Barometer gauge: open 270 degree dial, needle maps 960..1050 hPa.
    static function barometer(dc as Graphics.Dc, cx as Number, cy as Number, u as Number, hPa as Float, ring as Number, needle as Number) as Void {
        Ico.begin(dc, cx, cy, u);
        Ico.col(ring);
        Ico.arc(6.5, 7.0, 5.0, 225, 315, Graphics.ARC_CLOCKWISE);
        var f = (hPa - 960.0) / 90.0;
        if (f < 0.0) { f = 0.0; }
        if (f > 1.0) { f = 1.0; }
        var a = Math.toRadians(225.0 - f * 270.0);
        var dx = Math.cos(a);
        var dy = -Math.sin(a);
        Ico.col(needle);
        Ico.poly([[6.5 - dy * 0.7, 7.0 + dx * 0.7], [6.5 + dx * 3.8, 7.0 + dy * 3.8], [6.5 + dy * 0.7, 7.0 - dx * 0.7]]);
        Ico.circ(6.5, 7.0, 1.2);
    }

    //! Pressure trend: solid triangle on a stem (up / down), a flat dash for steady, two chevrons for a fast fall.
    static function trend(dc as Graphics.Dc, cx as Number, cy as Number, u as Number, dir as Number, c as Number) as Void {
        Ico.begin(dc, cx, cy, u);
        Ico.col(c);
        if (dir > 0) {
            Ico.poly([[6.5, 3.0], [9.5, 6.5], [3.5, 6.5]]);
            Ico.rect(6.0, 6.5, 1.0, 3.5);
        } else if (dir == -1) {
            Ico.poly([[6.5, 10.0], [9.5, 6.5], [3.5, 6.5]]);
            Ico.rect(6.0, 3.0, 1.0, 3.5);
        } else if (dir <= -2) {
            Ico.poly([[6.5, 7.0], [9.5, 3.5], [3.5, 3.5]]);
            Ico.poly([[6.5, 11.0], [9.5, 7.5], [3.5, 7.5]]);
        } else {
            Ico.rect(4.0, 6.0, 5.0, 1.0);
        }
    }

    static function bolt(dc as Graphics.Dc, cx as Number, cy as Number, u as Number, c as Number) as Void {
        Ico.begin(dc, cx, cy, u);
        Ico.col(c);
        Ico.poly([[7.5, 0.5], [2.5, 7.5], [6.2, 7.5], [5.2, 12.5], [10.5, 5.3], [6.8, 5.3]]);
    }

    static function battery(dc as Graphics.Dc, cx as Number, cy as Number, u as Number, pct as Number, frame as Number, level as Number) as Void {
        Ico.begin(dc, cx, cy, u);
        Ico.col(frame);
        Ico.rect(1.0, 3.0, 10.0, 1.0);
        Ico.rect(1.0, 9.0, 10.0, 1.0);
        Ico.rect(1.0, 3.0, 1.0, 7.0);
        Ico.rect(10.0, 3.0, 1.0, 7.0);
        Ico.rect(11.0, 5.0, 1.5, 3.0);
        var f = pct.toFloat() / 100.0;
        if (f > 1.0) { f = 1.0; }
        if (f > 0.04) {
            Ico.col(level);
            Ico.rect(3.0, 5.0, 6.0 * f, 3.0);
        }
    }

    //! Wind: solid kite arrow pointing downwind (bearingDeg = direction the wind comes FROM).
    static function windArrow(dc as Graphics.Dc, cx as Number, cy as Number, u as Number, bearingDeg as Number, c as Number) as Void {
        Ico.begin(dc, cx, cy, u);
        var a = Math.toRadians((bearingDeg + 180).toFloat());
        var s = Math.sin(a);
        var co = Math.cos(a);
        // local x right, y down; the arrow points up before turning clockwise by a
        var pts = [[0.0, -5.0], [2.8, 3.6], [0.0, 1.6], [-2.8, 3.6]];
        var out = [];
        for (var i = 0; i < 4; i++) {
            var x = pts[i][0];
            var y = pts[i][1];
            out.add([6.5 + x * co - y * s, 6.5 + x * s + y * co]);
        }
        Ico.col(c);
        Ico.poly(out);
    }

    // ---- glyphs for the configurable fields -------------------------------------------------

    static function flame(c as Number) as Void {
        Ico.col(c);
        Ico.poly([[6.5, 0.5], [10.5, 5.5], [11.0, 8.5], [9.0, 12.0], [4.0, 12.0], [2.0, 8.5], [2.5, 5.5], [4.5, 3.5], [5.5, 6.5]]);
    }
    static function pin(c as Number) as Void {
        Ico.col(c);
        Ico.circ(6.5, 5.0, 4.2);
        Ico.poly([[2.6, 6.6], [10.4, 6.6], [6.5, 12.5]]);
        Ico.col(Ico.bg);
        Ico.circ(6.5, 5.0, 1.6);
    }
    static function stairs(c as Number) as Void {
        Ico.col(c);
        Ico.rect(1.0, 9.0, 4.0, 3.0);
        Ico.rect(5.0, 6.0, 4.0, 6.0);
        Ico.rect(9.0, 3.0, 3.0, 9.0);
    }
    static function stopwatch(c as Number, filled as Boolean) as Void {
        Ico.col(c);
        Ico.rect(5.0, 0.5, 3.0, 1.5);
        Ico.circ(6.5, 7.5, 5.0);
        Ico.col(Ico.bg);
        Ico.circ(6.5, 7.5, 4.0);
        Ico.col(c);
        if (filled) { Ico.circ(6.5, 7.5, 2.5); } else { Ico.line(6.5, 7.5, 9.0, 5.0, 1.0); Ico.circ(6.5, 7.5, 1.0); }
    }
    static function zigzag(c as Number) as Void {
        Ico.col(c);
        var p = [[0.5, 7.0], [3.2, 3.5], [6.0, 10.0], [8.8, 2.5], [11.0, 8.0], [12.5, 6.5]];
        for (var i = 0; i < p.size() - 1; i++) { Ico.line(p[i][0], p[i][1], p[i + 1][0], p[i + 1][1], 1.2); }
    }
    static function drop(c as Number, hole as Boolean) as Void {
        Ico.col(c);
        Ico.circ(6.5, 8.5, 3.8);
        Ico.poly([[2.9, 7.6], [10.1, 7.6], [6.5, 0.8]]);
        if (hole) { Ico.col(Ico.bg); Ico.circ(6.5, 8.6, 1.6); }
    }
    static function lungs(c as Number) as Void {
        Ico.col(c);
        Ico.rect(6.0, 0.5, 1.0, 5.0);
        Ico.rrect(1.5, 3.5, 4.0, 8.5, 2.0);
        Ico.rrect(7.5, 3.5, 4.0, 8.5, 2.0);
    }
    static function hourglass(c as Number) as Void {
        Ico.col(c);
        Ico.rect(2.0, 0.5, 9.0, 1.0);
        Ico.rect(2.0, 11.5, 9.0, 1.0);
        Ico.poly([[3.0, 1.5], [10.0, 1.5], [6.5, 6.5]]);
        Ico.poly([[3.0, 11.5], [10.0, 11.5], [6.5, 6.5]]);
    }
    static function mountain(c as Number) as Void {
        Ico.col(c);
        Ico.poly([[0.5, 11.5], [5.0, 3.0], [7.6, 7.6], [9.2, 5.5], [12.5, 11.5]]);
    }
    static function bell(c as Number) as Void {
        Ico.col(c);
        Ico.circ(6.5, 5.5, 3.8);
        Ico.rect(2.7, 5.5, 7.6, 3.5);
        Ico.rrect(1.5, 8.5, 10.0, 1.6, 0.8);
        Ico.circ(6.5, 11.4, 1.2);
    }
    static function phone(c as Number, on as Boolean) as Void {
        Ico.col(c);
        Ico.rrect(3.5, 0.5, 6.0, 12.0, 1.2);
        Ico.col(Ico.bg);
        Ico.rect(4.5, 2.0, 4.0, 8.0);
        if (on) { Ico.col(c); Ico.rect(5.5, 5.5, 2.0, 2.0); }
    }
    static function alarm(c as Number) as Void {
        Ico.col(c);
        Ico.circ(6.5, 7.0, 5.0);
        Ico.col(Ico.bg);
        Ico.circ(6.5, 7.0, 4.0);
        Ico.col(c);
        Ico.rect(6.0, 4.0, 1.0, 3.5);
        Ico.rect(6.0, 6.5, 3.0, 1.0);
        Ico.line(1.0, 3.0, 3.5, 0.8, 1.2);
        Ico.line(12.0, 3.0, 9.5, 0.8, 1.2);
    }
    static function thermometer(c as Number) as Void {
        Ico.col(c);
        Ico.rrect(5.0, 0.5, 3.0, 9.0, 1.5);
        Ico.circ(6.5, 10.0, 2.6);
        Ico.col(Ico.bg);
        Ico.rect(6.0, 2.0, 1.0, 6.0);
    }
    static function umbrella(c as Number) as Void {
        Ico.col(c);
        Ico.circ(6.5, 6.5, 5.8);
        Ico.col(Ico.bg);
        Ico.rect(0.0, 6.5, 13.0, 7.0);
        Ico.col(c);
        Ico.rect(6.0, 6.0, 1.0, 5.0);
        Ico.rrect(3.6, 10.5, 3.4, 1.2, 0.6);
    }
    static function sunrise(c as Number, horizon as Number) as Void {
        Ico.col(c);
        Ico.circ(6.5, 9.5, 3.5);
        for (var i = 0; i < 5; i++) {
            var a = Math.toRadians(i * 45.0);
            var dx = Math.cos(a);
            var dy = -Math.sin(a);
            Ico.line(6.5 + dx * 4.6, 9.5 + dy * 4.6, 6.5 + dx * 6.2, 9.5 + dy * 6.2, 1.0);
        }
        Ico.col(Ico.bg);
        Ico.rect(0.0, 10.0, 13.0, 3.0);
        Ico.col(horizon);
        Ico.rect(0.5, 10.5, 12.0, 1.0);
    }

    //! One field glyph by type id (see FieldData). extra: hPa, wind bearing or battery percent.
    static function dataGlyph(dc as Graphics.Dc, type as Number, cx as Number, cy as Number, u as Number, c as Number, accent as Number, bgCol as Number, extra as Numeric) as Void {
        Ico.begin(dc, cx, cy, u);
        Ico.bg = bgCol;
        switch (type) {
            case 1: heart(dc, cx, cy, u, c); break;
            case 2: steps(dc, cx, cy, u, c); break;
            case 3: pin(c); break;
            case 4: flame(c); break;
            case 5: stairs(c); break;
            case 6: stopwatch(c, false); break;
            case 7: bolt(dc, cx, cy, u, c); break;
            case 8: zigzag(c); break;
            case 9: drop(c, true); break;
            case 10: lungs(c); break;
            case 11: hourglass(c); break;
            case 12: barometer(dc, cx, cy, u, extra.toFloat(), c, accent); break;
            case 13: mountain(c); break;
            case 14: battery(dc, cx, cy, u, extra.toNumber(), c, accent); break;
            case 15: battery(dc, cx, cy, u, extra.toNumber(), c, accent); break;
            case 16: bell(c); break;
            case 17: phone(c, extra.toNumber() != 0); break;
            case 18: alarm(c); break;
            case 19: thermometer(c); break;
            case 20: thermometer(c); break;
            case 21: windArrow(dc, cx, cy, u, extra.toNumber(), accent); break;
            case 22: drop(c, false); break;
            case 23: umbrella(c); break;
            case 24: sunrise(accent, c); break;
            case 25: thermometer(c); break;
            case 26: stopwatch(c, true); break;
            case 27: sun(accent, 0.85, 6.5, 6.5, true); break;
        }
    }
}
