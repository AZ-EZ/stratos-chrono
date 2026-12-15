import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.Weather;

//! Pure vector meteorological icon renderer for crisp scaling across 240px MIP and 454px AMOLED.
class VectorIcons {

    //! Draws a condition glyph centered at (cx, cy) with outer radius sizeR.
    static function drawWeatherIcon(
        dc as Graphics.Dc,
        cond as Number,
        cx as Number,
        cy as Number,
        sizeR as Number,
        isDay as Boolean,
        pal as ThemePalette
    ) as Void {
        switch (cond) {
            case Weather.CONDITION_CLEAR:
                if (isDay) {
                    drawSun(dc, cx, cy, sizeR, pal.solarArc);
                } else {
                    drawMoon(dc, cx, cy, sizeR, pal.accentPrimary);
                }
                break;

            case Weather.CONDITION_PARTLY_CLOUDY:
                if (isDay) {
                    drawSun(dc, cx - (sizeR / 3), cy - (sizeR / 4), (sizeR * 58) / 100, pal.solarArc);
                } else {
                    drawMoon(dc, cx - (sizeR / 3), cy - (sizeR / 4), (sizeR * 52) / 100, pal.accentPrimary);
                }
                drawCloud(dc, cx + (sizeR / 8), cy + (sizeR / 5), (sizeR * 76) / 100, pal.textPrimary, pal.textSecondary);
                break;

            case Weather.CONDITION_MOSTLY_CLOUDY:
            case Weather.CONDITION_CLOUDY:
                drawCloud(dc, cx - (sizeR / 6), cy - (sizeR / 8), (sizeR * 66) / 100, pal.textSecondary, pal.border);
                drawCloud(dc, cx + (sizeR / 10), cy + (sizeR / 6), (sizeR * 80) / 100, pal.textPrimary, pal.textSecondary);
                break;

            case Weather.CONDITION_RAIN:
            case Weather.CONDITION_LIGHT_RAIN:
            case Weather.CONDITION_HEAVY_RAIN:
            case Weather.CONDITION_SCATTERED_SHOWERS:
                drawCloud(dc, cx, cy - (sizeR / 6), (sizeR * 80) / 100, pal.textPrimary, pal.textSecondary);
                drawRainStreaks(dc, cx, cy + (sizeR / 4), sizeR, pal.precipColor, (cond == Weather.CONDITION_HEAVY_RAIN) ? 4 : 3);
                break;

            case Weather.CONDITION_THUNDERSTORMS:
            case Weather.CONDITION_SCATTERED_THUNDERSTORMS:
                drawCloud(dc, cx, cy - (sizeR / 5), (sizeR * 82) / 100, pal.textSecondary, pal.border);
                drawLightning(dc, cx, cy + (sizeR / 8), sizeR, pal.accentSecondary);
                break;

            case Weather.CONDITION_SNOW:
            case Weather.CONDITION_LIGHT_SNOW:
            case Weather.CONDITION_HEAVY_SNOW:
            case Weather.CONDITION_WINTRY_MIX:
            case Weather.CONDITION_LIGHT_RAIN_SNOW:
            case Weather.CONDITION_HEAVY_RAIN_SNOW:
            case Weather.CONDITION_HAIL:
                drawCloud(dc, cx, cy - (sizeR / 5), (sizeR * 78) / 100, pal.textPrimary, pal.textSecondary);
                drawSnowflakes(dc, cx, cy + (sizeR / 3), sizeR, pal.accentPrimary);
                break;

            case Weather.CONDITION_FOG:
            case Weather.CONDITION_HAZY:
                drawFog(dc, cx, cy, sizeR, pal.textSecondary);
                break;

            case Weather.CONDITION_WINDY:
                drawWindLines(dc, cx, cy, sizeR, pal.accentPrimary);
                break;

            default:
                drawCloud(dc, cx, cy, (sizeR * 75) / 100, pal.textSecondary, pal.border);
                break;
        }
    }

    static function drawSun(dc as Graphics.Dc, cx as Number, cy as Number, r as Number, col as Number) as Void {
        var coreR = (r * 45) / 100;
        if (coreR < 2) { coreR = 2; }
        dc.setColor(col, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(cx, cy, coreR);

        var rayIn = (r * 64) / 100;
        var rayOut = r;
        dc.setPenWidth(r >= 14 ? 2 : 1);
        for (var i = 0; i < 8; i++) {
            var a = i * 0.785398;
            var x1 = cx + Math.round(rayIn * Math.cos(a)).toNumber();
            var y1 = cy + Math.round(rayIn * Math.sin(a)).toNumber();
            var x2 = cx + Math.round(rayOut * Math.cos(a)).toNumber();
            var y2 = cy + Math.round(rayOut * Math.sin(a)).toNumber();
            dc.drawLine(x1, y1, x2, y2);
        }
    }

    //! True polygon crescent moon — never uses an opaque background-colored mask circle!
    static function drawMoon(dc as Graphics.Dc, cx as Number, cy as Number, r as Number, col as Number) as Void {
        var mr = (r * 76) / 100;
        if (mr < 3) { mr = 3; }
        var pts = [] as Array<Graphics.Point2D>;
        // Outer arc from -55 deg to +235 deg (around left side)
        for (var i = 0; i <= 8; i++) {
            var a = Math.toRadians(60.0 + (i * 27.5));
            pts.add([
                cx + Math.round(mr * Math.cos(a)).toNumber(),
                cy - Math.round(mr * Math.sin(a)).toNumber()
            ] as Graphics.Point2D);
        }
        // Inner concave curve returning from 280 deg back to 60 deg
        for (var j = 6; j >= 0; j--) {
            var b = Math.toRadians(60.0 + (j * 36.6));
            var ix = (cx + (mr * 38) / 100) + Math.round((mr * 72) / 100 * Math.cos(b)).toNumber();
            var iy = (cy - (mr * 22) / 100) - Math.round((mr * 72) / 100 * Math.sin(b)).toNumber();
            pts.add([ix, iy] as Graphics.Point2D);
        }
        dc.setColor(col, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon(pts);
    }

    static function drawCloud(dc as Graphics.Dc, cx as Number, cy as Number, r as Number, fillCol as Number, rimCol as Number) as Void {
        var baseW = (r * 135) / 100;
        var h = (r * 55) / 100;
        var leftX = cx - (baseW / 2);

        dc.setColor(fillCol, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(leftX, cy - (h / 6), baseW, (h * 75) / 100, (h * 38) / 100);
        dc.fillCircle(cx - (r * 26) / 100, cy - (r * 16) / 100, (r * 36) / 100);
        dc.fillCircle(cx + (r * 14) / 100, cy - (r * 28) / 100, (r * 44) / 100);
        dc.fillCircle(cx + (r * 46) / 100, cy - (r * 4) / 100, (r * 28) / 100);

        dc.setColor(rimCol, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(1);
        dc.drawLine(leftX + (r / 5), cy + (h / 2), leftX + baseW - (r / 5), cy + (h / 2));
    }

    static function drawRainStreaks(dc as Graphics.Dc, cx as Number, cy as Number, r as Number, col as Number, count as Number) as Void {
        dc.setColor(col, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(r >= 14 ? 2 : 1);
        var span = (r * 90) / 100;
        var step = (count > 1) ? (span / (count - 1)) : 0;
        var startX = cx - (span / 2);
        var len = (r * 45) / 100;
        if (len < 3) { len = 3; }

        for (var i = 0; i < count; i++) {
            var x = startX + (i * step);
            var yOff = (i % 2 == 1) ? (r / 8) : 0;
            dc.drawLine(x, cy + yOff, x - (len / 2), cy + yOff + len);
        }
    }

    static function drawLightning(dc as Graphics.Dc, cx as Number, cy as Number, r as Number, col as Number) as Void {
        dc.setColor(col, Graphics.COLOR_TRANSPARENT);
        var s = (r * 55) / 100;
        if (s < 4) { s = 4; }
        var pts = [
            [cx + (s / 5), cy - (s / 3)] as Graphics.Point2D,
            [cx - (s / 3), cy + (s / 6)] as Graphics.Point2D,
            [cx + (s / 10), cy + (s / 6)] as Graphics.Point2D,
            [cx - (s / 4), cy + s] as Graphics.Point2D,
            [cx + (s / 2), cy + (s / 10)] as Graphics.Point2D,
            [cx + (s / 12), cy + (s / 10)] as Graphics.Point2D
        ] as Array<Graphics.Point2D>;
        dc.fillPolygon(pts);
    }

    static function drawSnowflakes(dc as Graphics.Dc, cx as Number, cy as Number, r as Number, col as Number) as Void {
        dc.setColor(col, Graphics.COLOR_TRANSPARENT);
        var dotR = (r >= 14) ? 2 : 1;
        var dx = (r * 38) / 100;
        dc.fillCircle(cx - dx, cy + (r / 8), dotR);
        dc.fillCircle(cx, cy + (r / 3), dotR);
        dc.fillCircle(cx + dx, cy + (r / 8), dotR);
    }

    static function drawFog(dc as Graphics.Dc, cx as Number, cy as Number, r as Number, col as Number) as Void {
        dc.setColor(col, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(r >= 14 ? 2 : 1);
        var hw = (r * 75) / 100;
        var dy = (r * 30) / 100;
        dc.drawLine(cx - hw, cy - dy, cx + hw, cy - dy);
        dc.drawLine(cx - (hw * 85) / 100, cy, cx + hw, cy);
        dc.drawLine(cx - hw, cy + dy, cx + (hw * 75) / 100, cy + dy);
    }

    static function drawWindLines(dc as Graphics.Dc, cx as Number, cy as Number, r as Number, col as Number) as Void {
        dc.setColor(col, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(r >= 14 ? 2 : 1);
        var hw = (r * 75) / 100;
        var dy = (r * 28) / 100;
        dc.drawLine(cx - hw, cy - dy, cx + (hw * 65) / 100, cy - dy);
        dc.drawLine(cx - (hw * 80) / 100, cy, cx + hw, cy);
        dc.drawLine(cx - hw, cy + dy, cx + (hw * 50) / 100, cy + dy);
    }
}
