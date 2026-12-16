#!/usr/bin/env python3
"""Stratos Chrono sky-ring bodies: a realistic sun and 24 moon phases, rendered per screen size.

The moon is lit as a sphere: for phase f (0 new, 0.5 full) the sun direction is L = (sin 2pi f, 0, -cos 2pi f) with
the viewer on +z, so the terminator curves like the real one and the dark side keeps a faint earthshine. The lit
side carries the main maria. AMOLED screens get smooth full colour; MIP screens get the 64-colour palette with a
hard terminator. Writes resources-round-<N>x<N>/drawables/sky.xml + sky_*.png and review/sky-sheet.png.
Re-run after changing the art:  python3 tools/make_sky_icons.py
"""
import math
import random
from pathlib import Path
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
SCREENS = {218: "mip", 240: "mip", 260: "mip", 280: "mip", 360: "amoled", 390: "amoled", 416: "amoled", 454: "amoled"}
PHASES = 24
SS = 8

# Main lunar maria as (x, y, radius, depth) on the unit disc (x right, y down, as seen from the northern hemisphere).
MARIA = [(-0.38, -0.35, 0.30, 0.55),   # Imbrium
         (0.20, -0.42, 0.20, 0.50),    # Serenitatis
         (0.42, -0.05, 0.24, 0.50),    # Tranquillitatis
         (0.62, -0.32, 0.13, 0.55),    # Crisium
         (-0.62, 0.05, 0.32, 0.45),    # Procellarum
         (-0.18, 0.42, 0.20, 0.40),    # Nubium
         (0.50, 0.32, 0.16, 0.40),     # Fecunditatis
         (0.08, 0.05, 0.12, 0.35)]     # Vaporum / Sinus Medii


def moon_diameter(screen):
    return max(19, round(0.18 * screen / 2))


def mix(a, b, t):
    return tuple(a[k] + (b[k] - a[k]) * t for k in range(3))


def craters():
    # Deterministic crater field (x, y, radius, depth) on the unit disc, plus the bright rayed crater Tycho.
    rnd = random.Random(7)
    out = [(-0.20, 0.62, 0.09, 0.30), (0.05, 0.70, 0.06, 0.25), (-0.55, -0.05, 0.07, 0.25)]
    while len(out) < 46:
        x, y = rnd.uniform(-0.95, 0.95), rnd.uniform(-0.95, 0.95)
        if x * x + y * y > 0.85:
            continue
        r = rnd.choice([0.03, 0.04, 0.05, 0.06, 0.08])
        out.append((x, y, r, rnd.uniform(0.15, 0.35)))
    return out


CRATERS = craters()


def moon(phase, d, mip):
    n = d * SS
    img = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    px = img.load()
    lx, lz = math.sin(2 * math.pi * phase), -math.cos(2 * math.pi * phase)
    lit_hi = (238, 238, 234) if not mip else (255, 255, 255)
    mare = (122, 123, 128) if not mip else (170, 170, 170)
    crater_floor = (150, 150, 152)
    dark = (30, 36, 50) if not mip else (85, 85, 85)
    for j in range(n):
        y = (j + 0.5) / n * 2 - 1
        for i in range(n):
            x = (i + 0.5) / n * 2 - 1
            rr = x * x + y * y
            if rr > 1.0:
                continue
            z = math.sqrt(1 - rr)
            ndl = x * lx + z * lz
            lit = (1.0 if ndl > 0 else 0.0) if mip else min(1.0, max(0.0, (ndl + 0.02) / 0.07))
            m = 0.0
            for (mx, my, mr, depth) in MARIA:
                dd = ((x - mx) ** 2 + (y - my) ** 2) / (mr * mr)
                if dd < 1.0:
                    m = max(m, depth * (1 - dd) ** 0.5)
            if mip:
                surface = mare if m > 0.2 else lit_hi
            else:
                surface = mix(lit_hi, mare, m)
                for (cx_, cy_, cr, cd) in CRATERS:
                    dd = math.hypot(x - cx_, y - cy_) / cr
                    if dd < 1.0:
                        surface = mix(surface, crater_floor, cd * (1 - dd * dd))
                    elif dd < 1.25:
                        surface = mix(surface, (255, 255, 252), 0.35 * (1 - (dd - 1) / 0.25))
                surface = mix(surface, (170, 170, 168), 0.30 * (1 - z) ** 1.5)  # limb darkening
            col = mix(dark, surface, lit)
            px[i, j] = (round(col[0]), round(col[1]), round(col[2]), 255)
    out = img.resize((d, d), Image.Resampling.LANCZOS)
    a = img.getchannel("A").resize((d, d), Image.Resampling.BOX)
    if mip:
        a = a.point(lambda v: 255 if v >= 128 else 0)
        rgb = out.convert("RGB").point(lambda v: int(v / 85 + 0.5) * 85)
    else:
        rgb = out.convert("RGB").filter(ImageFilter.UnsharpMask(radius=1, percent=70, threshold=2))
    res = rgb.convert("RGBA")
    res.putalpha(a)
    return res


def sun(d, mip):
    """Clean sun: a crisp gradient disc (0.70 d) with 12 solid tapered rays, on a canvas of 1.40 d. No blur."""
    w = round(d * 1.40) | 1
    n = w * SS
    img = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    px = img.load()
    c = n / 2.0
    R = d * 0.70 * SS / 2.0
    for j in range(n):
        for i in range(n):
            dx, dy = i + 0.5 - c, j + 0.5 - c
            r = math.hypot(dx, dy) / R
            if r <= 1.0:
                if mip:
                    col = (255, 255, 85) if r < 0.55 else ((255, 255, 0) if r < 0.85 else (255, 170, 0))
                else:
                    core, mid, edge = (255, 252, 214), (255, 212, 40), (255, 160, 0)
                    col = mix(core, mid, min(1, r / 0.55)) if r < 0.55 else mix(mid, edge, (r - 0.55) / 0.45)
                px[i, j] = (round(col[0]), round(col[1]), round(col[2]), 255)
            elif 1.22 < r < 1.95:
                ang = math.atan2(dy, dx)
                k = (ang / (math.pi / 6)) % 1.0
                half = 0.20 * (1.95 - r) / 0.73   # ray tapers to a point
                if k < half or k > 1 - half:
                    col = (255, 170, 0) if mip else mix((255, 196, 40), (255, 150, 0), (r - 1.22) / 0.73)
                    px[i, j] = (round(col[0]), round(col[1]), round(col[2]), 255)
    a = img.getchannel("A").resize((w, w), Image.Resampling.BOX)
    rgb = img.convert("RGB").resize((w, w), Image.Resampling.BOX)
    if mip:
        a = a.point(lambda v: 255 if v >= 128 else 0)
        rgb = rgb.point(lambda v: int(v / 85 + 0.5) * 85)
    else:
        # un-premultiply the edges (background was black) so rays stay bright to the tip
        ap = a.load(); rp = rgb.load()
        for y in range(w):
            for x in range(w):
                av = ap[x, y]
                if 0 < av < 255:
                    rp[x, y] = tuple(min(255, round(v * 255 / av)) for v in rp[x, y])
    res = rgb.convert("RGBA")
    res.putalpha(a)
    return res


def palette_xml(im):
    cols = sorted({"%02X%02X%02X" % p[:3] for p in im.getdata() if p[3]})
    return '<palette disableTransparency="false">' + "".join(f"<color>{c}</color>" for c in cols) + "</palette>"


def main():
    sheet = []
    for screen, panel in SCREENS.items():
        mip = panel == "mip"
        out = ROOT / f"resources-round-{screen}x{screen}" / "drawables"
        out.mkdir(parents=True, exist_ok=True)
        for old in out.glob("sky_*.png"):
            old.unlink()
        d = moon_diameter(screen)
        xml = []
        s = sun(d, mip)
        s.save(out / "sky_sun.png", optimize=True)
        xml.append(f'<bitmap id="SkySun" filename="sky_sun.png" dithering="none">' + (palette_xml(s) if mip else "") + "</bitmap>")
        row = [s]
        for p in range(PHASES):
            m = moon(p / PHASES, d, mip)
            m.save(out / f"sky_moon{p}.png", optimize=True)
            xml.append(f'<bitmap id="SkyMoon{p}" filename="sky_moon{p}.png" dithering="none">' + (palette_xml(m) if mip else "") + "</bitmap>")
            row.append(m)
        (out / "sky.xml").write_text("<drawables>" + "".join(xml) + "</drawables>\n")
        sheet.append((screen, row))
    # review sheet at 4x on a dark dial
    rows = []
    for screen, row in sheet:
        sc = 4 if screen < 300 else 3
        W = sum(im.width * sc + 6 for im in row) + 6
        H = max(im.height for im in row) * sc + 12
        strip = Image.new("RGB", (W, H), "#0A101D")
        x = 6
        for im in row:
            big = im.resize((im.width * sc, im.height * sc), Image.Resampling.NEAREST)
            strip.paste(big, (x, 6 + (H - 12 - big.height) // 2), big)
            x += big.width + 6
        rows.append(strip)
    Wt = max(r.width for r in rows)
    out = Image.new("RGB", (Wt, sum(r.height for r in rows)), "#000000")
    y = 0
    for r in rows:
        out.paste(r, (0, y))
        y += r.height
    (ROOT / "review").mkdir(exist_ok=True)
    out.save(ROOT / "review" / "sky-sheet.png")
    print("sky icons written; moon diameters:", {s: moon_diameter(s) for s in SCREENS})


if __name__ == "__main__":
    main()
