import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

//! Pre-rendered weather icon bitmaps (tools/make_weather_icons.py writes one set per screen size into
//! resources-round-<N>x<N>; the compiler picks the folder for each watch). Only the icons on screen are kept loaded.
module WeatherIcons {
    var cache as Dictionary = {};
    //! Hour numeral currently covered by the sky ring's sun or moon (0 = none).
    var hiddenNumeral as Number = 0;

    //! Bitmap kind for a Garmin (or mapped Open-Meteo) condition code.
    //! 0 clear 1 night 2 partly 3 nightpartly 4 cloudy 5 rain 6 heavyrain 7 storm 8 snow 9 sleet 10 fog 11 wind 12 unknown
    function kindFor(cond as Number, isDay as Boolean) as Number {
        switch (cond) {
            case 7: case 18: case 19: case 21: case 44: case 47: case 49: case 50: return 9;
        }
        var k = VectorIcons.kind(cond);
        switch (k) {
            case 0: return isDay ? 0 : 1;
            case 1: return isDay ? 2 : 3;
            case 2: return 4;
            case 3: return 5;
            case 4: return 6;
            case 5: return 7;
            case 6: return 8;
            case 7: return 10;
            case 8: return 11;
        }
        return 4;
    }

    function clear() as Void {
        cache = {};
    }

    function resource(kind as Number, hero as Boolean, light as Boolean) {
        if (hero) {
            if (light) {
                return [Rez.Drawables.WxHL0, Rez.Drawables.WxHL1, Rez.Drawables.WxHL2, Rez.Drawables.WxHL3, Rez.Drawables.WxHL4,
                        Rez.Drawables.WxHL5, Rez.Drawables.WxHL6, Rez.Drawables.WxHL7, Rez.Drawables.WxHL8, Rez.Drawables.WxHL9,
                        Rez.Drawables.WxHL10, Rez.Drawables.WxHL11, Rez.Drawables.WxHL12][kind];
            }
            return [Rez.Drawables.WxHD0, Rez.Drawables.WxHD1, Rez.Drawables.WxHD2, Rez.Drawables.WxHD3, Rez.Drawables.WxHD4,
                    Rez.Drawables.WxHD5, Rez.Drawables.WxHD6, Rez.Drawables.WxHD7, Rez.Drawables.WxHD8, Rez.Drawables.WxHD9,
                    Rez.Drawables.WxHD10, Rez.Drawables.WxHD11, Rez.Drawables.WxHD12][kind];
        }
        if (light) {
            return [Rez.Drawables.WxFL0, Rez.Drawables.WxFL1, Rez.Drawables.WxFL2, Rez.Drawables.WxFL3, Rez.Drawables.WxFL4,
                    Rez.Drawables.WxFL5, Rez.Drawables.WxFL6, Rez.Drawables.WxFL7, Rez.Drawables.WxFL8, Rez.Drawables.WxFL9,
                    Rez.Drawables.WxFL10, Rez.Drawables.WxFL11, Rez.Drawables.WxFL12][kind];
        }
        return [Rez.Drawables.WxFD0, Rez.Drawables.WxFD1, Rez.Drawables.WxFD2, Rez.Drawables.WxFD3, Rez.Drawables.WxFD4,
                Rez.Drawables.WxFD5, Rez.Drawables.WxFD6, Rez.Drawables.WxFD7, Rez.Drawables.WxFD8, Rez.Drawables.WxFD9,
                Rez.Drawables.WxFD10, Rez.Drawables.WxFD11, Rez.Drawables.WxFD12][kind];
    }

    function bitmap(kind as Number, hero as Boolean, light as Boolean) {
        var key = kind * 4 + (hero ? 0 : 2) + (light ? 1 : 0);
        var b = cache.get(key);
        if (b == null) {
            try {
                b = WatchUi.loadResource(resource(kind, hero, light));
            } catch (e) {
                b = null;
            }
            if (b != null) {
                // Keep at most the hero and the four fan icons (plus a little slack when the forecast changes).
                if (cache.size() > 8) { cache = {}; }
                cache.put(key, b);
            }
        }
        return b;
    }

    //! Draws the icon centred on (cx, cy); returns its width (0 when nothing was drawn).
    function draw(dc as Graphics.Dc, cond as Number, cx as Number, cy as Number, isDay as Boolean, hero as Boolean, light as Boolean) as Number {
        var b = bitmap(kindFor(cond, isDay), hero, light);
        if (b == null) { return 0; }
        var w = b.getWidth();
        var h = b.getHeight();
        dc.drawBitmap(cx - w / 2, cy - h / 2, b);
        return w;
    }
}
