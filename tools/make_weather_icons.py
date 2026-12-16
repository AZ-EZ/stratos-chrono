#!/usr/bin/env python3
"""Stratos Chrono weather icons: vector art drawn 12x supersampled with Pillow, box-downsampled to each screen,
then (MIP screens) snapped to the 64-colour panel palette with hard alpha, so what is drawn is what the watch shows.

Writes resources-round-<N>x<N>/drawables/weather.xml + wx_*.png for every screen size Stratos supports, and
review/weather-sheet.png. Re-run after changing the art:  python3 tools/make_weather_icons.py

Kinds (index = resource id number, see source/WeatherIcons.mc):
 0 clear  1 night  2 partly  3 nightpartly  4 cloudy  5 rain  6 heavyrain  7 storm  8 snow  9 sleet  10 fog
 11 wind  12 unknown
Sizes: H = hero (current weather), F = forecast fan. Themes: D = dark dials, L = the light Nordic Alabaster dial.
"""
import math
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter, ImageChops

ROOT = Path(__file__).resolve().parents[1]
SS = 12
KINDS = ["clear", "night", "partly", "nightpartly", "cloudy", "rain", "heavyrain", "storm", "snow", "sleet",
         "fog", "wind", "unknown"]
SCREENS = {218: "mip", 240: "mip", 260: "mip", 280: "mip", 360: "amoled", 390: "amoled", 416: "amoled", 454: "amoled"}
CW, CH = 48.0, 40.0          # design canvas (units); origin at the centre, +y down


def sizes(screen):
    r = screen / 2.0
    hero = max(30, round(0.32 * r))
    fan = max(19, round((0.19 if screen <= 280 else 0.155) * r))
    return {"H": (hero, round(hero * CH / CW)), "F": (fan, round(fan * CH / CW))}


# ---- colours -------------------------------------------------------------------------------
# Each entry: (top, bottom) gradient for AMOLED, flat colour for MIP is taken from the MIP table.
AMOLED_D = {
    "cloud": ("#FFFFFF", "#F1F5FA"), "cloud_base": "#DCE4EE", "cloud_rear": ("#D3DCE7", "#B3C0CF"),
    "cloud_dark": ("#E2E8EF", "#B8C4D2"), "sun": ("#FFF35C", "#FFC000"), "sun_tick": "#FFB000",
    "moon": ("#FFFDEB", "#F7E6A8"), "spark": "#FFFFFF", "rain": "#3FC0FF", "rain_heavy": "#1E90FF",
    "bolt": ("#FFF04A", "#FFB000"), "snow": "#FFFFFF", "fog": ("#FFFFFF", "#D2DAE4"), "wind": "#F0FAFF",
    "wind_tip": "#7FD4FF", "unknown": "#FFFFFF", "halo": "#000000",
}
MIP_D = {
    "cloud": "#FFFFFF", "cloud_base": "#AAAAAA", "cloud_rear": "#AAAAAA", "cloud_dark": "#AAAAAA",
    "sun": "#FFFF00", "sun_tick": "#FFAA00", "moon": "#FFFFAA", "spark": "#FFFFFF", "rain": "#55AAFF",
    "rain_heavy": "#00AAFF", "bolt": "#FFFF00", "snow": "#FFFFFF", "fog": "#FFFFFF", "wind": "#FFFFFF",
    "wind_tip": "#55FFFF", "unknown": "#FFFFFF", "halo": "#000000",
}
AMOLED_L = {
    "cloud": ("#E2E8F0", "#A3B1C4"), "cloud_base": "#7C8BA0", "cloud_rear": ("#A9B6C8", "#8392A8"),
    "cloud_dark": ("#94A3B8", "#64748B"), "sun": ("#FFC233", "#F59E0B"), "sun_tick": "#EA580C",
    "moon": ("#D9A514", "#B7860B"), "spark": "#B7860B", "rain": "#0284C7", "rain_heavy": "#0369A1",
    "bolt": ("#F59E0B", "#EA580C"), "snow": "#0284C7", "fog": ("#64748B", "#475569"), "wind": "#475569",
    "wind_tip": "#0284C7", "unknown": "#64748B", "halo": "#0F172A",
}
MIP_L = {
    "cloud": "#AAAAAA", "cloud_base": "#555555", "cloud_rear": "#555555", "cloud_dark": "#555555",
    "sun": "#FFAA00", "sun_tick": "#FF5500", "moon": "#AAAA00", "spark": "#AAAA00", "rain": "#0055AA",
    "rain_heavy": "#0055FF", "bolt": "#FF5500", "snow": "#0055FF", "fog": "#555555", "wind": "#555555",
    "wind_tip": "#0055AA", "unknown": "#555555", "halo": "#000000",
}


class Art:
    def __init__(self, w, h, colors, mip, small):
        self.w, self.h = w, h
        self.k = w / CW * SS                   # supersampled pixels per unit
        self.W, self.H = w * SS, h * SS
        self.rgb = Image.new("RGB", (self.W, self.H), "#000000")
        self.alpha = Image.new("L", (self.W, self.H), 0)
        self.c, self.mip, self.small = colors, mip, small

    def P(self, x, y):
        return (self.W / 2 + x * self.k, self.H / 2 + y * self.k)

    def mask(self):
        return Image.new("L", (self.W, self.H), 0)

    def circle(self, m, x, y, r):
        ImageDraw.Draw(m).ellipse(self.P(x - r, y - r) + self.P(x + r, y + r), fill=255)

    def rrect(self, m, x0, y0, x1, y1, r):
        ImageDraw.Draw(m).rounded_rectangle(self.P(x0, y0) + self.P(x1, y1), radius=r * self.k, fill=255)

    def poly(self, m, pts):
        ImageDraw.Draw(m).polygon([self.P(*p) for p in pts], fill=255)

    def stroke(self, m, pts, w):
        d = ImageDraw.Draw(m)
        d.line([self.P(*p) for p in pts], fill=255, width=max(1, round(w * self.k)), joint="curve")
        for p in (pts[0], pts[-1]):
            self.circle(m, p[0], p[1], w / 2)

    def paint(self, m, key):
        """Fill mask m with colour key (vertical gradient on AMOLED when the colour is a pair)."""
        col = self.c[key]
        if isinstance(col, tuple):
            if self.mip:
                col = col[0]
            else:
                box = m.getbbox()
                if box is None:
                    return
                top, bot = Image.new("RGB", (1, 1), col[0]).getpixel((0, 0)), Image.new("RGB", (1, 1), col[1]).getpixel((0, 0))
                grad = Image.new("RGB", (1, self.H))
                y0, y1 = box[1], max(box[1] + 1, box[3])
                for y in range(self.H):
                    t = min(1.0, max(0.0, (y - y0) / (y1 - y0)))
                    grad.putpixel((0, y), tuple(round(top[i] + (bot[i] - top[i]) * t) for i in range(3)))
                self.rgb.paste(grad.resize((self.W, self.H)), mask=m)
                self.alpha.paste(255, mask=m)
                return
        self.rgb.paste(col, mask=m)
        self.alpha.paste(255, mask=m)

    def cut(self, m, gap):
        """Clear a transparent gap of `gap` units around mask m (so the front shape separates from what is behind)."""
        g = max(3, int(gap * self.k) | 1)
        grown = m.filter(ImageFilter.MaxFilter(g if g < 60 else 59))
        self.alpha.paste(0, mask=grown)
        self.rgb.paste("#000000", mask=grown)

    # ---- motifs ----------------------------------------------------------------------------
    def cloud(self, x, y, s=1.0, body="cloud", sep=True):
        m = self.mask()
        # Full cumulus: wide flat base, big central dome, two shoulder domes (fills the icon box like WOP's).
        self.rrect(m, x - 22.5 * s, y + 1 * s, x + 22.5 * s, y + 11.5 * s, 5.2 * s)
        self.circle(m, x - 2.5 * s, y - 2.5 * s, 10.8 * s)
        self.circle(m, x - 14 * s, y + 3 * s, 6.5 * s)
        if not self.small:
            self.circle(m, x + 11.5 * s, y + 1 * s, 7.4 * s)
        else:
            self.circle(m, x + 10 * s, y + 2 * s, 7 * s)
        if sep:
            self.cut(m, 1.4)
        self.paint(m, body)
        if body == "cloud":
            # Darker base band gives the cloud weight (one flat band on MIP).
            band = self.mask()
            self.rrect(band, x - 22.5 * s, y + (9.8 if not self.mip else 9.6) * s, x + 22.5 * s, y + 11.5 * s, 2.4 * s)
            band = ImageChops.multiply(band, m)
            self.paint(band, "cloud_base")
        return m

    def sun(self, x, y, s=1.0, ticks=12, only_upper=False):
        tick = self.mask()
        n = 8 if self.small else ticks
        for i in range(n):
            a = 2 * math.pi * i / n
            dx, dy = math.sin(a), -math.cos(a)
            if only_upper and not (dy < 0.2 or dx > 0.6):
                continue
            major = (i % (n // 4) == 0)
            r0, r1 = (10.5, 16.0) if major else (11.0, 15.0)
            self.stroke(tick, [(x + dx * r0 * s, y + dy * r0 * s), (x + dx * r1 * s, y + dy * r1 * s)],
                        (3.2 if self.small else 2.8) * s)
        self.paint(tick, "sun_tick")
        disc = self.mask()
        self.circle(disc, x, y, 8.5 * s)
        self.paint(disc, "sun")
        if self.mip:
            core = self.mask()
            self.circle(core, x, y, 7.0 * s)
            rim = ImageChops.subtract(disc, core)
            self.paint(rim, "sun_tick")

    def moon(self, x, y, s=1.0, sparks=True):
        m = self.mask()
        self.circle(m, x - 2 * s, y, 13 * s)
        bite = self.mask()
        self.circle(bite, x + 4 * s, y - 3 * s, 11 * s)
        m = ImageChops.subtract(m, bite)
        self.paint(m, "moon")
        if sparks and not self.small:
            for (sx, sy, r) in ((11, -9, 3.5), (14, 7, 2.2)):
                sp = self.mask()
                X, Y, R = x + sx * s, y + sy * s, r * s
                self.poly(sp, [(X, Y - R), (X + R * .28, Y - R * .28), (X + R, Y), (X + R * .28, Y + R * .28),
                               (X, Y + R), (X - R * .28, Y + R * .28), (X - R, Y), (X - R * .28, Y - R * .28)])
                self.paint(sp, "spark")

    def streaks(self, xs, y0, y1, w, key):
        m = self.mask()
        lean = math.tan(math.radians(20)) * (y1 - y0)
        for x in xs:
            self.stroke(m, [(x + lean / 2, y0), (x - lean / 2, y1)], w)
        self.paint(m, key)

    def flakes(self, pts, r):
        m = self.mask()
        arms = 2 if self.small else 3
        for (x, y) in pts:
            for i in range(arms):
                a = math.pi * i / arms
                dx, dy = math.sin(a) * r, math.cos(a) * r
                self.stroke(m, [(x - dx, y - dy), (x + dx, y + dy)], 2.4 if self.small else 2.2)
        self.paint(m, "snow")

    def finish(self, halo):
        rgb = self.rgb.resize((self.w, self.h), Image.Resampling.BOX)
        a = self.alpha.resize((self.w, self.h), Image.Resampling.BOX)
        if self.mip:
            a = a.point(lambda v: 255 if v >= 128 else 0)
            rgb = rgb.point(lambda v: int(v / 85 + 0.5) * 85)
        else:
            a = a.point(lambda v: 0 if v < 64 else (255 if v >= 192 else 160))
        # Un-premultiply: box filter darkened edge colours where alpha < 1.
        out = Image.new("RGBA", (self.w, self.h))
        ap = a.load(); rp = rgb.load(); op = out.load()
        araw = self.alpha.resize((self.w, self.h), Image.Resampling.BOX).load()
        for yy in range(self.h):
            for xx in range(self.w):
                av = ap[xx, yy]
                if av == 0:
                    op[xx, yy] = (0, 0, 0, 0)
                    continue
                cov = max(1, araw[xx, yy]) / 255.0
                c = rp[xx, yy]
                if not self.mip:
                    c = tuple(min(255, round(v / cov)) for v in c)
                op[xx, yy] = (c[0], c[1], c[2], av)
        if halo:
            hm = out.getchannel("A").point(lambda v: 255 if v else 0).filter(ImageFilter.MaxFilter(3))
            ring = ImageChops.subtract(hm, out.getchannel("A").point(lambda v: 255 if v else 0))
            hc = Image.new("RGBA", (self.w, self.h), self.c["halo"])
            out = Image.composite(hc, out, ring)
        return out


def draw(kind, w, h, colors, mip, small):
    a = Art(w, h, colors, mip, small)
    if kind == 0:
        a.sun(0, 0, 1.15)
    elif kind == 1:
        a.moon(0, 1, 1.32)
    elif kind in (2, 3):
        if kind == 2:
            a.sun(9, -8, 0.75, only_upper=True)
        else:
            a.moon(9, -7, 0.62, sparks=False)
        a.cloud(-2, 6)
    elif kind == 4:
        a.cloud(8, -6, 0.7, body="cloud_rear", sep=False)
        a.cloud(-2, 4)
    elif kind in (5, 6, 7, 8, 9):
        dark = kind in (6, 7)
        a.cloud(0, -6, body="cloud_dark" if dark else "cloud")
        if kind == 5:
            a.streaks([-6, 6] if small else [-9, 0, 9], 9, 16, 3.2 if small else 3.0, "rain")
        elif kind == 6:
            a.streaks([-10, 0, 10] if small else [-12, -4, 4, 12], 8.5, 17, 3.0, "rain_heavy")
        elif kind == 7:
            bolt = a.mask()
            pts = [(3, 3), (-5, 12), (-1, 12), (-3, 19), (6, 9), (1.5, 9), (4, 3)]
            a.poly(bolt, pts)
            a.cut(bolt, 1.2)
            a.paint(bolt, "bolt")
            if not small:
                a.streaks([-13, 13], 9, 15, 2.4, "rain")
        elif kind == 8:
            a.flakes([(-7, 13), (7, 13)] if small else [(-10, 12), (0, 16), (10, 12)], 4.4 if small else 4.0)
        else:
            a.streaks([-9], 9, 16, 2.6, "rain")
            a.flakes([(1, 13)], 3.6)
            a.streaks([10], 9, 16, 2.6, "rain")
    elif kind == 10:
        m = a.mask()
        bars = [(-16, -9, 10), (-10, -3, 17), (-17, 3, 12), (-8, 9, 15)] if not small else [(-15, -7, 12), (-12, 0, 16), (-16, 7, 10)]
        for (x0, y, x1) in bars:
            a.stroke(m, [(x0, y), (x1, y)], 4.0 if small else 3.6)
        a.paint(m, "fog")
    elif kind == 11:
        m = a.mask()
        a.stroke(m, [(-18, -8), (8, -8)], 3.0)
        a.stroke(m, [(-14, 8), (4, 8)], 3.0)
        a.paint(m, "wind")
        curl = a.mask()
        pts = [(-20, 0), (12, 0)]
        for i in range(0, 28):
            ang = math.radians(90 - i * 10)
            pts.append((12 + 4.5 * math.cos(ang), -4.5 + 4.5 * math.sin(ang)))
        a.stroke(curl, pts, 3.0)
        a.paint(curl, "wind_tip")
    else:
        m = a.mask()
        n = 8 if small else 12
        for i in range(n):
            ang = 2 * math.pi * i / n
            a.stroke(m, [(math.sin(ang) * 10, -math.cos(ang) * 10), (math.sin(ang) * 14.5, -math.cos(ang) * 14.5)], 2.6)
        a.circle(m, 0, 0, 3.2)
        a.paint(m, "unknown")
    return a


def bottom_align(im, w, h):
    box = im.getchannel("A").getbbox()
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    if box:
        crop = im.crop(box)
        out.paste(crop, ((w - crop.width) // 2, h - crop.height))
    return out


def palette_xml(im):
    cols = sorted({"%02X%02X%02X" % p[:3] for p in im.getdata() if p[3]})
    return '<palette disableTransparency="false">' + "".join(f"<color>{c}</color>" for c in cols) + "</palette>"


def main():
    sheet_rows = []
    for screen, panel in SCREENS.items():
        mip = panel == "mip"
        out = ROOT / f"resources-round-{screen}x{screen}" / "drawables"
        out.mkdir(parents=True, exist_ok=True)
        for old in out.glob("wx_*.png"):
            old.unlink()
        xml = []
        row = []
        for theme, (amo, mp) in (("D", (AMOLED_D, MIP_D)), ("L", (AMOLED_L, MIP_L))):
            colors = mp if mip else amo
            for size, (w, h) in sizes(screen).items():
                for k, name in enumerate(KINDS):
                    art = draw(k, w, h, colors, mip, size == "F")
                    im = bottom_align(art.finish(halo=(theme == "L")), w, h)
                    fn = f"wx_{name}_{size.lower()}_{theme.lower()}.png"
                    im.save(out / fn, optimize=True)
                    attrs = f'id="Wx{size}{theme}{k}" filename="{fn}" dithering="none"'
                    xml.append(f"<bitmap {attrs}>" + (palette_xml(im) if mip else "") + "</bitmap>")
                    row.append((theme, size, im))
        (out / "weather.xml").write_text("<drawables>" + "".join(xml) + "</drawables>\n")
        sheet_rows.append((screen, row))
    # Review sheet: each screen's dark hero + fan sets on a dark dial, light set on a light dial, at 3x.
    cell = 3
    rows = []
    for screen, row in sheet_rows:
        for theme, bg in (("D", "#0A101D"), ("L", "#F8FAFC")):
            ims = [im for (t, s, im) in row if t == theme]
            wsum = sum(im.width * cell + 8 for im in ims) + 8
            hmax = max(im.height for im in ims) * cell + 16
            strip = Image.new("RGB", (wsum, hmax), bg)
            x = 8
            for im in ims:
                big = im.resize((im.width * cell, im.height * cell), Image.Resampling.NEAREST)
                strip.paste(big, (x, 8), big)
                x += big.width + 8
            rows.append(strip)
    W = max(r.width for r in rows)
    sheet = Image.new("RGB", (W, sum(r.height for r in rows)), "#000000")
    y = 0
    for r in rows:
        sheet.paste(r, (0, y))
        y += r.height
    (ROOT / "review").mkdir(exist_ok=True)
    sheet.save(ROOT / "review" / "weather-sheet.png")
    print("weather icons written for", list(SCREENS))


if __name__ == "__main__":
    main()
