#!/usr/bin/env python3
"""Pixel-accurate Round 2 simulator & launcher icon generator for Stratos Chrono."""

import math
import os
import sys
from PIL import Image, ImageDraw, ImageFont

FONT_PATHS = [
    "/System/Library/Fonts/SFNS.ttf",
    "/System/Library/Fonts/Supplemental/DIN Alternate Bold.ttf",
    "/System/Library/Fonts/Helvetica.ttc",
    "/System/Library/Fonts/Supplemental/Arial Bold.ttf",
]


def load_font(size: int, bold: bool = False):
    candidates = [
        "/System/Library/Fonts/Supplemental/DIN Alternate Bold.ttf",
        "/System/Library/Fonts/SFNS.ttf",
        "/System/Library/Fonts/Helvetica.ttc",
    ] if bold else FONT_PATHS
    for p in candidates:
        if os.path.exists(p):
            try:
                return ImageFont.truetype(p, size)
            except Exception:
                pass
    return ImageFont.load_default()


def hex_rgb(val: int):
    return ((val >> 16) & 0xFF, (val >> 8) & 0xFF, val & 0xFF)


def quantize_rgb222(img: Image.Image) -> Image.Image:
    """Quantizes an RGB image to Garmin 64-color RGB222 (0x00, 0x55, 0xAA, 0xFF)."""
    px = img.load()
    w, h = img.size
    lut = [0, 85, 170, 255]
    for y in range(h):
        for x in range(w):
            r, g, b = px[x, y][:3]
            px[x, y] = (
                lut[min(3, (r + 42) // 85)],
                lut[min(3, (g + 42) // 85)],
                lut[min(3, (b + 42) // 85)],
            )
    return img


def get_palette(theme_id: int, is_mip: bool):
    if not is_mip:
        palettes = {
            0: dict(
                bg=0x04070D, dialRing=0x121B2E, dialInner=0x0A101D, dialCenter=0x111C33,
                panelBg=0x0E1728, border=0x263856, tickMajor=0xE2E8F0, tickMinor=0x475569,
                textPrimary=0xF8FAFC, textSecondary=0xA6B6CC, textMuted=0x7C90AB,
                accentPrimary=0x38BDF8, accentSecondary=0xF59E0B, accentAlert=0xFF4D4D,
                accentGood=0x22C55E, handLight=0xF1F5F9, handShadow=0x64748B,
                handLume=0xE0F2FE, secondHand=0xFF5A36, precipColor=0x0EA5E9,
                solarArc=0xFBBF24, shadowCol=0x020306, isLight=False, isMip=False,
            ),
            1: dict(
                bg=0xE8EEF5, dialRing=0xD5DFE9, dialInner=0xF8FAFC, dialCenter=0xFFFFFF,
                panelBg=0xE2E8F0, border=0x94A3B8, tickMajor=0x0F172A, tickMinor=0x94A3B8,
                textPrimary=0x0F172A, textSecondary=0x334155, textMuted=0x475569,
                accentPrimary=0x0284C7, accentSecondary=0xD97706, accentAlert=0xDC2626,
                accentGood=0x16A34A, handLight=0x1E293B, handShadow=0x64748B,
                handLume=0x0F172A, secondHand=0xEA580C, precipColor=0x0284C7,
                solarArc=0xD97706, shadowCol=0x94A3B8, isLight=True, isMip=False,
            ),
            2: dict(
                bg=0x040705, dialRing=0x111C15, dialInner=0x09100B, dialCenter=0x101C14,
                panelBg=0x0E1912, border=0x243D2D, tickMajor=0xDCFCE7, tickMinor=0x3F624D,
                textPrimary=0xECFDF5, textSecondary=0x86EFAC, textMuted=0x6EE7B7,
                accentPrimary=0x4ADE80, accentSecondary=0xFBBF24, accentAlert=0xEF4444,
                accentGood=0x22C55E, handLight=0xDCFCE7, handShadow=0x3F624D,
                handLume=0x86EFAC, secondHand=0xF59E0B, precipColor=0x2DD4BF,
                solarArc=0xFBBF24, shadowCol=0x010302, isLight=False, isMip=False,
            ),
            3: dict(
                bg=0x080604, dialRing=0x1D1610, dialInner=0x130E0A, dialCenter=0x1F1710,
                panelBg=0x1A130D, border=0x453424, tickMajor=0xF5DEB3, tickMinor=0x6E563D,
                textPrimary=0xFFF8EB, textSecondary=0xD6C3A5, textMuted=0xA89070,
                accentPrimary=0xE5A952, accentSecondary=0xF97316, accentAlert=0xFB7185,
                accentGood=0x84CC16, handLight=0xF5D799, handShadow=0x8C6B38,
                handLume=0xFFF3D6, secondHand=0xFB7185, precipColor=0xD97706,
                solarArc=0xFBBF24, shadowCol=0x030201, isLight=False, isMip=False,
            ),
        }
    else:
        palettes = {
            0: dict(
                bg=0x000000, dialRing=0x000055, dialInner=0x000000, dialCenter=0x000000,
                panelBg=0x000000, border=0x555555, tickMajor=0xFFFFFF, tickMinor=0x555555,
                textPrimary=0xFFFFFF, textSecondary=0xAAAAAA, textMuted=0xAAAAAA,
                accentPrimary=0x00AAFF, accentSecondary=0xFFAA00, accentAlert=0xFF0000,
                accentGood=0x00FF00, handLight=0xFFFFFF, handShadow=0xAAAAAA,
                handLume=0xFFFFFF, secondHand=0xFF5500, precipColor=0x00AAFF,
                solarArc=0xFFAA00, shadowCol=0x000000, isLight=False, isMip=True,
            ),
            1: dict(
                bg=0xFFFFFF, dialRing=0xAAAAAA, dialInner=0xFFFFFF, dialCenter=0xFFFFFF,
                panelBg=0xFFFFFF, border=0x555555, tickMajor=0x000000, tickMinor=0x555555,
                textPrimary=0x000000, textSecondary=0x000000, textMuted=0x555555,
                accentPrimary=0x0055AA, accentSecondary=0xFF5500, accentAlert=0xAA0000,
                accentGood=0x00AA00, handLight=0x000000, handShadow=0x555555,
                handLume=0x000000, secondHand=0xFF5500, precipColor=0x0055FF,
                solarArc=0xFFAA00, shadowCol=0xAAAAAA, isLight=True, isMip=True,
            ),
        }
    return palettes.get(theme_id, palettes[0])


def thermal_color(temp_c: float, is_mip: bool) -> int:
    if is_mip:
        if temp_c <= 4.0: return 0x55FFFF
        if temp_c <= 11.0: return 0x00AAFF
        if temp_c <= 19.0: return 0x00FFAA
        if temp_c <= 26.0: return 0x55FF55
        return 0xFFAA00
    if temp_c <= 4.0: return 0x67E8F9
    if temp_c <= 11.0: return 0x38BDF8
    if temp_c <= 19.0: return 0x34D399
    if temp_c <= 26.0: return 0xA3E635
    return 0xFBBF24


def draw_garmin_arc(draw: ImageDraw.ImageDraw, cx, cy, r, a_start_ccw, a_end_ccw, width, color_rgb):
    bbox = [cx - r, cy - r, cx + r, cy + r]
    s = (-a_end_ccw) % 360
    e = (-a_start_ccw) % 360
    if e <= s:
        e += 360
    draw.arc(bbox, start=s, end=e, fill=color_rgb, width=max(1, int(width)))


def fill_annular_sector(draw: ImageDraw.ImageDraw, cx, cy, r0, r1, deg0, deg1, color_rgb, steps=10):
    pts = []
    for i in range(steps + 1):
        a = math.radians(deg0 + (deg1 - deg0) * i / steps)
        pts.append((cx + int(round(r1 * math.cos(a))), cy - int(round(r1 * math.sin(a)))))
    for j in range(steps, -1, -1):
        b = math.radians(deg0 + (deg1 - deg0) * j / steps)
        pts.append((cx + int(round(r0 * math.cos(b))), cy - int(round(r0 * math.sin(b)))))
    draw.polygon(pts, fill=color_rgb)


def draw_weather_icon(draw, cond, cx, cy, size_r, is_day, pal):
    def draw_sun(x, y, r, col):
        cr = max(2, int(r * 0.45))
        draw.ellipse([x - cr, y - cr, x + cr, y + cr], fill=col)
        for i in range(8):
            a = i * math.pi / 4
            draw.line([
                x + int(round(r * 0.64 * math.cos(a))), y + int(round(r * 0.64 * math.sin(a))),
                x + int(round(r * math.cos(a))), y + int(round(r * math.sin(a)))
            ], fill=col, width=2 if r >= 14 else 1)

    def draw_moon(x, y, r, col):
        mr = max(3, int(r * 0.76))
        pts = []
        for i in range(9):
            a = math.radians(60.0 + i * 27.5)
            pts.append((x + int(round(mr * math.cos(a))), y - int(round(mr * math.sin(a)))))
        for j in range(6, -1, -1):
            b = math.radians(60.0 + j * 36.6)
            ix = (x + int(mr * 0.38)) + int(round(mr * 0.72 * math.cos(b)))
            iy = (y - int(mr * 0.22)) - int(round(mr * 0.72 * math.sin(b)))
            pts.append((ix, iy))
        draw.polygon(pts, fill=col)

    def draw_cloud(x, y, r, fill_c, rim_c):
        bw = int(r * 1.35)
        h = int(r * 0.55)
        lx = x - bw // 2
        draw.rounded_rectangle([lx, y - h // 6, lx + bw, y - h // 6 + int(h * 0.75)], radius=max(2, int(h * 0.38)), fill=fill_c)
        for dx, dy, cr in [(-0.26, -0.16, 0.36), (0.14, -0.28, 0.44), (0.46, -0.04, 0.28)]:
            ccx, ccy, crr = int(x + r * dx), int(y + r * dy), max(2, int(r * cr))
            draw.ellipse([ccx - crr, ccy - crr, ccx + crr, ccy + crr], fill=fill_c)
        draw.line([lx + r // 5, y + h // 2, lx + bw - r // 5, y + h // 2], fill=rim_c, width=1)

    if cond == "CLEAR":
        if is_day:
            draw_sun(cx, cy, size_r, hex_rgb(pal["solarArc"]))
        else:
            draw_moon(cx, cy, size_r, hex_rgb(pal["accentPrimary"]))
    elif cond == "PT_CLOUDY":
        if is_day:
            draw_sun(cx - size_r // 3, cy - size_r // 4, int(size_r * 0.58), hex_rgb(pal["solarArc"]))
        else:
            draw_moon(cx - size_r // 3, cy - size_r // 4, int(size_r * 0.52), hex_rgb(pal["accentPrimary"]))
        draw_cloud(cx + size_r // 8, cy + size_r // 5, int(size_r * 0.76), hex_rgb(pal["textPrimary"]), hex_rgb(pal["textSecondary"]))
    elif cond in ("CLOUDY", "MST_CLOUDY"):
        draw_cloud(cx - size_r // 6, cy - size_r // 8, int(size_r * 0.66), hex_rgb(pal["textSecondary"]), hex_rgb(pal["border"]))
        draw_cloud(cx + size_r // 10, cy + size_r // 6, int(size_r * 0.80), hex_rgb(pal["textPrimary"]), hex_rgb(pal["textSecondary"]))
    elif cond in ("RAIN", "HVY_RAIN", "SHOWERS"):
        draw_cloud(cx, cy - size_r // 6, int(size_r * 0.80), hex_rgb(pal["textPrimary"]), hex_rgb(pal["textSecondary"]))
        cnt = 4 if cond == "HVY_RAIN" else 3
        span = int(size_r * 0.9)
        step = span // max(1, cnt - 1)
        sx = cx - span // 2
        ln = max(3, int(size_r * 0.45))
        for i in range(cnt):
            x = sx + i * step
            yo = size_r // 8 if i % 2 == 1 else 0
            draw.line([x, cy + size_r // 4 + yo, x - ln // 2, cy + size_r // 4 + yo + ln], fill=hex_rgb(pal["precipColor"]), width=2 if size_r >= 14 else 1)
    elif cond == "STORM":
        draw_cloud(cx, cy - size_r // 5, int(size_r * 0.82), hex_rgb(pal["textSecondary"]), hex_rgb(pal["border"]))
        s = max(4, int(size_r * 0.55))
        by = cy + size_r // 8
        pts = [
            (cx + s // 5, by - s // 3), (cx - s // 3, by + s // 6),
            (cx + s // 10, by + s // 6), (cx - s // 4, by + s),
            (cx + s // 2, by + s // 10), (cx + s // 12, by + s // 10)
        ]
        draw.polygon(pts, fill=hex_rgb(pal["accentSecondary"]))
    elif cond == "SNOW":
        draw_cloud(cx, cy - size_r // 5, int(size_r * 0.78), hex_rgb(pal["textPrimary"]), hex_rgb(pal["textSecondary"]))
        dr = 2 if size_r >= 14 else 1
        dx = int(size_r * 0.38)
        for fx, fy in [(cx - dx, cy + size_r // 3 + size_r // 8), (cx, cy + size_r // 3 + size_r // 3), (cx + dx, cy + size_r // 3 + size_r // 8)]:
            draw.ellipse([fx - dr, fy - dr, fx + dr, fy + dr], fill=hex_rgb(pal["accentPrimary"]))


def draw_baro_trend(draw, cx, cy, sz, trend_dir, col):
    w = 2 if sz >= 5 else 1
    if trend_dir > 0:
        draw.line([cx, cy + sz, cx, cy - sz], fill=col, width=w)
        draw.line([cx - 3, cy - sz + 3, cx, cy - sz], fill=col, width=w)
        draw.line([cx + 3, cy - sz + 3, cx, cy - sz], fill=col, width=w)
    elif trend_dir < 0:
        draw.line([cx, cy - sz, cx, cy + sz], fill=col, width=w)
        draw.line([cx - 3, cy + sz - 3, cx, cy + sz], fill=col, width=w)
        draw.line([cx + 3, cy + sz - 3, cx, cy + sz], fill=col, width=w)
        if trend_dir == -2:
            draw.line([cx + 5, cy - sz, cx + 5, cy + sz], fill=col, width=w)
            draw.line([cx + 3, cy + sz - 3, cx + 5, cy + sz], fill=col, width=w)
            draw.line([cx + 7, cy + sz - 3, cx + 5, cy + sz], fill=col, width=w)
    else:
        draw.line([cx - sz, cy, cx + sz, cy], fill=col, width=w)
        draw.line([cx + sz - 3, cy - 2, cx + sz, cy], fill=col, width=w)
        draw.line([cx + sz - 3, cy + 2, cx + sz, cy], fill=col, width=w)


def render_watch(scenario: dict, size: int = 454, theme_id: int = 0, is_mip: bool = False, aod: bool = False) -> Image.Image:
    pal = get_palette(theme_id, is_mip)
    img = Image.new("RGB", (size, size), (0, 0, 0) if aod else hex_rgb(pal["bg"]))
    draw = ImageDraw.Draw(img)

    cx = cy = size // 2
    r = size // 2

    f_xtiny = load_font(max(10, int(r * 0.084)), bold=False)
    f_micro = load_font(max(9, int(r * 0.072)), bold=True)
    f_tiny = load_font(max(11, int(r * 0.105)), bold=True)
    f_small = load_font(max(12, int(r * 0.120)), bold=True)
    f_med = load_font(max(14, int(r * 0.155)), bold=True)

    hour = scenario["hour"]
    minute = scenario["minute"]
    sec = scenario["sec"]

    if aod:
        for i in range(12):
            a = math.radians(90 - i * 30)
            draw.line([
                cx + int(round(r * 0.90 * math.cos(a))), cy - int(round(r * 0.90 * math.sin(a))),
                cx + int(round(r * 0.95 * math.cos(a))), cy - int(round(r * 0.95 * math.sin(a)))
            ], fill=hex_rgb(0x334155), width=2)

        bw, bh = int(r * 0.46), int(r * 0.19)
        by = cy - int(r * 0.54)
        lx0, rx0, by1 = cx - bw // 2, cx + bw // 2, by + bh
        for x0, y0, x1, y1 in [
            (lx0, by, lx0 + 8, by), (lx0, by, lx0, by + 6),
            (rx0, by, rx0 - 8, by), (rx0, by, rx0, by + 6),
            (lx0, by1, lx0 + 8, by1), (lx0, by1, lx0, by1 - 6),
            (rx0, by1, rx0 - 8, by1), (rx0, by1, rx0, by1 - 6),
        ]:
            draw.line([x0, y0, x1, y1], fill=hex_rgb(0x1E293B), width=1)
        draw.text((cx, by + bh // 2), f"{hour:02d}:{minute:02d}", font=f_tiny, fill=hex_rgb(0x64748B), anchor="mm")

        w_str = f"{scenario['temp']}° | {scenario['alert']}"
        if scenario["storm"]:
            w_str += f" | !{scenario['baro_num']}"
        w_col = 0x9A6B2F if scenario["storm"] else 0x4E7496
        draw.text((cx, cy + int(r * 0.46)), w_str, font=f_xtiny, fill=hex_rgb(w_col), anchor="mm")

        for ang, lf, wf, rcol, tcol in [
            (math.radians(90 - ((hour % 12) + minute / 60.0) * 30), 0.54, 0.044, 0x64748B, 0x334155),
            (math.radians(90 - minute * 6.0), 0.77, 0.035, 0x94A3B8, 0x475569),
        ]:
            ln, hw = r * lf, r * wf
            ux, uy = math.cos(ang), -math.sin(ang)
            rx, ry = -uy, ux
            bx, byp = cx + int(round(r * 0.08 * ux)), cy + int(round(r * 0.08 * uy))
            shd, ske = ln * 0.74, ln * 0.72
            lx, ly = cx + int(round(shd * ux - hw * rx)), cy + int(round(shd * uy - hw * ry))
            rxp, ryp = cx + int(round(shd * ux + hw * rx)), cy + int(round(shd * uy + hw * ry))
            tx, ty = cx + int(round(ln * ux)), cy + int(round(ln * uy))
            draw.polygon([(cx + int(round(ske * ux)), cy + int(round(ske * uy))), (lx, ly), (tx, ty), (rxp, ryp)], fill=hex_rgb(tcol))
            draw.line([bx, byp, lx, ly, tx, ty, rxp, ryp, bx, byp], fill=hex_rgb(rcol), width=2)
        draw.ellipse([cx - 4, cy - 4, cx + 4, cy + 4], outline=hex_rgb(0x64748B), width=1)
        return img

    # 1. Subtle radial dial depth on AMOLED
    if not is_mip:
        rr = int(r * 0.89)
        draw.ellipse([cx - rr, cy - rr, cx + rr, cy + rr], fill=hex_rgb(pal["dialInner"]))
        c0 = hex_rgb(pal["dialInner"])
        c1 = hex_rgb(pal["dialCenter"])
        for step in range(12, 0, -1):
            frac = 1.0 - step / 12.0
            rad_s = int(rr * step / 12.0)
            col = tuple(int(c0[k] + (c1[k] - c0[k]) * frac * 0.7) for k in range(3))
            draw.ellipse([cx - rad_s, cy - rad_s, cx + rad_s, cy + rad_s], fill=col)

    # 2. Stepped Chapter Rehaut + Solar Horizon Arc
    rr_b = int(r * 0.89)
    draw.ellipse([cx - rr_b, cy - rr_b, cx + rr_b, cy + rr_b], outline=hex_rgb(pal["border"]), width=1)
    for i in range(60):
        a = math.radians(90 - i * 6)
        ca, sa = math.cos(a), math.sin(a)
        if i % 5 == 0:
            card = (i % 15 == 0)
            rin, rout = r * (0.87 if card else 0.89), r * 0.95
            col = hex_rgb(pal["accentPrimary"] if card else pal["tickMajor"])
            w = (3 if r >= 180 else 2) if card else (2 if r >= 180 else 1)
            if i == 0 and r >= 180:
                draw.line([cx - 4, cy - int(rin), cx - 4, cy - int(rout)], fill=col, width=w)
                draw.line([cx + 4, cy - int(rin), cx + 4, cy - int(rout)], fill=col, width=w)
            else:
                draw.line([cx + int(round(rin * ca)), cy - int(round(rin * sa)), cx + int(round(rout * ca)), cy - int(round(rout * sa))], fill=col, width=w)
        elif r >= 150:
            rin, rout = r * 0.91, r * 0.94
            draw.line([cx + int(round(rin * ca)), cy - int(round(rin * sa)), cx + int(round(rout * ca)), cy - int(round(rout * sa))], fill=hex_rgb(pal["tickMinor"]), width=1)

    solar_r = int(r * 0.97)
    draw_garmin_arc(draw, cx, cy, solar_r, 52, 128, 3 if r >= 180 else 2, hex_rgb(pal["border"]))
    for e, deg_e in enumerate((128.0, 52.0)):
        ea = Math.radians(deg_e) if False else math.radians(deg_e)
        ec = hex_rgb(pal["solarArc"] if e == 0 else pal["accentPrimary"])
        draw.line([
            cx + int(round((solar_r - 3) * math.cos(ea))), cy - int(round((solar_r - 3) * math.sin(ea))),
            cx + int(round((solar_r + 3) * math.cos(ea))), cy - int(round((solar_r + 3) * math.sin(ea)))
        ], fill=ec, width=1)

    prog = scenario["solar_prog"]
    pip_deg = 128.0 - prog * 76.0
    s_col = hex_rgb(pal["solarArc"] if scenario["is_day"] else pal["accentPrimary"])
    if prog > 0.02:
        draw_garmin_arc(draw, cx, cy, solar_r, pip_deg, 128, 3 if r >= 180 else 2, s_col)
    pr = math.radians(pip_deg)
    px, py = cx + int(round(solar_r * math.cos(pr))), cy - int(round(solar_r * math.sin(pr)))
    prad = 4 if r >= 180 else 3
    draw.ellipse([px - prad, py - prad, px + prad, py + prad], fill=s_col)

    # 3. Dedicated 0.845R Peripheral Seconds Track
    trk_r = int(r * 0.845)
    draw.ellipse([cx - trk_r, cy - trk_r, cx + trk_r, cy + trk_r], outline=hex_rgb(pal["dialRing"]), width=1)

    # 4. Corner Battery Arcs (0.78R, labels safely inward at 0.60R)
    arc_r = int(r * 0.78)
    pen_w = 5 if r >= 180 else 3
    label_r = int(r * 0.60)
    draw_garmin_arc(draw, cx, cy, arc_r, 126, 158, pen_w, hex_rgb(pal["dialRing"]))
    bb = scenario["bb"]
    draw_garmin_arc(draw, cx, cy, arc_r, 158 - bb / 100.0 * 32.0, 158, pen_w, hex_rgb(pal["accentPrimary"]))
    bbrad = math.radians(142)
    draw.text((cx + int(round(label_r * math.cos(bbrad))), cy - int(round(label_r * math.sin(bbrad)))), f"BB {bb}", font=f_xtiny, fill=hex_rgb(pal["textSecondary"]), anchor="mm")

    draw_garmin_arc(draw, cx, cy, arc_r, 22, 54, pen_w, hex_rgb(pal["dialRing"]))
    bat = scenario["bat"]
    bcol = pal["accentAlert"] if bat <= 15 else (pal["accentSecondary"] if bat <= 30 else pal["accentGood"])
    draw_garmin_arc(draw, cx, cy, arc_r, 54 - bat / 100.0 * 32.0, 54, pen_w, hex_rgb(bcol))
    btrad = math.radians(38)
    draw.text((cx + int(round(label_r * math.cos(btrad))), cy - int(round(label_r * math.sin(btrad)))), f"{bat}% {scenario['bat_days']}d", font=f_xtiny, fill=hex_rgb(pal["textSecondary"]), anchor="mm")

    # 5. Upper-Center Machined Split-Bracket Chrono Aperture
    draw.text((cx, cy - int(r * 0.68)), scenario["date"], font=f_xtiny, fill=hex_rgb(pal["accentPrimary"]), anchor="mm")
    bw, bh = int(r * 0.54), int(r * 0.25)
    bx0, by = cx - bw // 2, cy - int(r * 0.57)
    draw.rectangle([bx0, by, bx0 + bw, by + bh], fill=hex_rgb(pal["panelBg"]))
    draw.line([bx0, by, bx0 + bw, by], fill=hex_rgb(pal["border"]), width=1)
    draw.line([bx0, by + bh, bx0 + bw, by + bh], fill=hex_rgb(pal["dialRing"]), width=1)
    tl = 10 if r >= 180 else 6
    tw = 2 if r >= 180 else 1
    for x0, y0, x1, y1 in [
        (bx0, by, bx0 + tl, by), (bx0, by, bx0, by + tl),
        (bx0 + bw, by, bx0 + bw - tl, by), (bx0 + bw, by, bx0 + bw, by + tl),
        (bx0, by + bh, bx0 + tl, by + bh), (bx0, by + bh, bx0, by + bh - tl),
        (bx0 + bw, by + bh, bx0 + bw - tl, by + bh), (bx0 + bw, by + bh, bx0 + bw, by + bh - tl),
    ]:
        draw.line([x0, y0, x1, y1], fill=hex_rgb(pal["accentPrimary"]), width=tw)
    t_font = f_med if r >= 160 else f_small
    draw.text((cx, by + bh // 2), f"{hour:02d}:{minute:02d}", font=t_font, fill=hex_rgb(pal["textPrimary"]), anchor="mm")

    # 6. Left Stage: Live Weather Nowcast & Circular Wind Compass
    sx = cx - int(r * 0.45)
    row1_y = cy - int(r * 0.17)
    draw_weather_icon(draw, scenario["cond"], sx - int(r * 0.15), row1_y, int(r * 0.11), scenario["is_day"], pal)
    draw.text((sx + int(r * 0.13), row1_y), f"{scenario['temp']}°", font=t_font, fill=hex_rgb(pal["textPrimary"]), anchor="mm")
    draw.text((sx, cy - int(r * 0.02)), f"{scenario['cond_lbl']}  {scenario['hi']}°/{scenario['lo']}°", font=f_xtiny, fill=hex_rgb(pal["textSecondary"]), anchor="mm")

    row3_y = cy + int(r * 0.085)
    comp_r = 9 if r >= 180 else 6
    comp_x = sx - int(r * 0.24)
    draw.ellipse([comp_x - comp_r, row3_y - comp_r, comp_x + comp_r, row3_y + comp_r], outline=hex_rgb(pal["border"]), width=1)
    draw.point((comp_x, row3_y - comp_r), fill=hex_rgb(pal["textMuted"]))
    wrad = math.radians(90 - (scenario["wind_deg"] + 180))
    inner = comp_r - 2
    tx, ty = comp_x + int(round(inner * math.cos(wrad))), row3_y - int(round(inner * math.sin(wrad)))
    tlx, tly = comp_x - int(round(inner * 0.75 * math.cos(wrad))), row3_y + int(round(inner * 0.75 * math.sin(wrad)))
    draw.line([tlx, tly, tx, ty], fill=hex_rgb(pal["accentPrimary"]), width=2 if comp_r >= 8 else 1)
    bl = 4.0 if comp_r >= 8 else 3.0
    for barb in (wrad + 2.45, wrad - 2.45):
        draw.line([tx, ty, tx + int(round(bl * math.cos(barb))), ty - int(round(bl * math.sin(barb)))], fill=hex_rgb(pal["accentPrimary"]), width=2 if comp_r >= 8 else 1)
    w_lbl = scenario["wind_lbl"] + (" km/h" if r >= 180 else "k")
    draw.text((sx + int(r * 0.06), row3_y), w_lbl, font=f_xtiny, fill=hex_rgb(pal["textMuted"]), anchor="mm")

    # 7. Right Stage: HR + Zone, Barometer + Vector Arrow, Steps
    tx_s = cx + int(r * 0.45)
    r1_y = cy - int(r * 0.19)
    bar_w = int(r * 0.36)
    bx = tx_s - bar_w // 2
    hr, zone = scenario["hr"], scenario["hr_zone"]
    hr_col = pal["accentAlert"] if zone >= 4 else (pal["accentSecondary"] if zone == 3 else pal["textPrimary"])
    draw.text((tx_s, r1_y), f"{hr} BPM Z{zone}", font=f_xtiny, fill=hex_rgb(hr_col), anchor="mm")
    seg_w = (bar_w - 8) // 5
    b_y = r1_y + int(r * 0.06)
    for z in range(1, 6):
        sc = pal["border"]
        if zone >= z:
            sc = pal["accentPrimary"] if z <= 2 else (pal["accentGood"] if z == 3 else (pal["accentSecondary"] if z == 4 else pal["accentAlert"]))
        draw.rectangle([bx + (z - 1) * (seg_w + 2), b_y, bx + (z - 1) * (seg_w + 2) + seg_w, b_y + 3], fill=hex_rgb(sc))

    r2_y = cy - int(r * 0.02)
    pcol = pal["accentAlert"] if scenario["storm"] else pal["textSecondary"]
    p_txt = ("! " if scenario["storm"] else "") + f"{scenario['baro_num']} hPa"
    draw.text((tx_s - int(r * 0.03), r2_y), p_txt, font=f_xtiny, fill=hex_rgb(pcol), anchor="mm")
    draw_baro_trend(draw, tx_s + int(r * 0.22), r2_y, 5 if r >= 180 else 4, scenario["baro_dir"], hex_rgb(pcol))

    r3_y = cy + int(r * 0.08)
    draw.text((tx_s, r3_y), scenario["steps_lbl"], font=f_xtiny, fill=hex_rgb(pal["textPrimary"]), anchor="mm")
    sby = r3_y + int(r * 0.055)
    draw.rectangle([bx, sby, bx + bar_w, sby + 3], fill=hex_rgb(pal["border"]))
    fw = int(bar_w * min(1.0, scenario["step_ratio"]))
    if fw > 0:
        draw.rectangle([bx, sby, bx + fw, sby + 3], fill=hex_rgb(pal["accentGood"] if scenario["step_ratio"] >= 1.0 else pal["accentPrimary"]))

    # 8. Lower 4-Sector Radial Retrograde Meteo-Fan (210°..330°, r=0.21R..0.78R)
    r_in, r_out = int(r * 0.21), int(r * 0.78)
    fill_annular_sector(draw, cx, cy, r_in, r_out, 210.0, 330.0, hex_rgb(pal["panelBg"]), steps=24)

    for i, sector in enumerate(scenario["sectors"]):
        a0 = 210.0 + i * 30.0
        a1 = a0 + 30.0
        ac = a0 + 15.0
        is_alert = bool(sector.get("alert"))

        if is_alert and not is_mip:
            fill_annular_sector(draw, cx, cy, r_in + 1, r_out - 1, a0 + 0.5, a1 - 0.5, hex_rgb(pal["dialRing"]))

        rim_col = pal["accentAlert"] if is_alert else thermal_color(sector["temp"], is_mip)
        fill_annular_sector(draw, cx, cy, int(r * 0.75), r_out, a0 + 1.0, a1 - 1.0, hex_rgb(rim_col))

        if sector["precip"] >= 15:
            pfrac = min(1.0, sector["precip"] / 100.0)
            p_max = int(r * 0.265)
            p_fill = r_in + int((p_max - r_in) * pfrac)
            if p_fill > r_in + 1:
                pcol = pal["accentAlert"] if is_alert else pal["precipColor"]
                fill_annular_sector(draw, cx, cy, r_in, p_fill, a0 + 1.2, a1 - 1.2, hex_rgb(pcol))

        cr = math.radians(ac)
        cc, sc = math.cos(cr), math.sin(cr)
        draw.text((cx + int(round(r * 0.69 * cc)), cy - int(round(r * 0.69 * sc))), sector["hour"], font=f_xtiny, fill=hex_rgb(pal["accentAlert"] if is_alert else pal["textSecondary"]), anchor="mm")
        draw_weather_icon(draw, sector["cond"], cx + int(round(r * 0.575 * cc)), cy - int(round(r * 0.575 * sc)), int(r * 0.058), sector["is_day"], pal)
        draw.text((cx + int(round(r * 0.46 * cc)), cy - int(round(r * 0.46 * sc))), f"{sector['temp']}°", font=f_xtiny, fill=hex_rgb(pal["textPrimary"]), anchor="mm")
        if sector["precip"] >= 15:
            p_txt_col = pal["accentAlert"] if is_alert else pal["accentPrimary"]
            draw.text((cx + int(round(r * 0.345 * cc)), cy - int(round(r * 0.345 * sc))), f"{sector['precip']}%", font=f_micro, fill=hex_rgb(p_txt_col), anchor="mm")

    draw_garmin_arc(draw, cx, cy, r_in, 210, 330, 1, hex_rgb(pal["border"]))
    draw_garmin_arc(draw, cx, cy, r_out, 210, 330, 1, hex_rgb(pal["border"]))
    for k in range(5):
        sr = math.radians(210.0 + k * 30.0)
        draw.line([
            cx + int(round(r_in * math.cos(sr))), cy - int(round(r_in * math.sin(sr))),
            cx + int(round(r_out * math.cos(sr))), cy - int(round(r_out * math.sin(sr)))
        ], fill=hex_rgb(pal["border"]), width=1)

    # 9. Ultra-sleek Openwork Dauphine Hands (open 0.12L..0.85L, compact tip 0.84L..1.00L)
    for ang, lf, wf, is_hr in [
        (math.radians(90 - ((hour % 12) + minute / 60.0) * 30), 0.54, 0.044, True),
        (math.radians(90 - (minute + sec / 60.0) * 6), 0.77, 0.035, False),
    ]:
        ln = r * lf
        hw = max(3.0, r * wf)
        ux, uy = math.cos(ang), -math.sin(ang)
        rx, ry = -uy, ux
        base_d, sh_d, tip_start = r * 0.08, ln * 0.85, ln * 0.84
        rw = 2 if r >= 180 else 1

        pBL = (cx + int(round(base_d * ux - hw * 0.55 * rx)), cy + int(round(base_d * uy - hw * 0.55 * ry)))
        pBR = (cx + int(round(base_d * ux + hw * 0.55 * rx)), cy + int(round(base_d * uy + hw * 0.55 * ry)))
        pSL = (cx + int(round(sh_d * ux - hw * rx)), cy + int(round(sh_d * uy - hw * ry)))
        pSR = (cx + int(round(sh_d * ux + hw * rx)), cy + int(round(sh_d * uy + hw * ry)))
        pT = (cx + int(round(ln * ux)), cy + int(round(ln * uy)))

        if not is_mip:
            off = 2 if is_hr else 3
            draw.line([(pBL[0] + off, pBL[1] + off), (pSL[0] + off, pSL[1] + off), (pT[0] + off, pT[1] + off), (pSR[0] + off, pSR[1] + off)], fill=hex_rgb(pal["shadowCol"]), width=rw)

        draw.line([pBL, pSL, pT], fill=hex_rgb(pal["handLight"]), width=rw)
        draw.line([pBL, pBR], fill=hex_rgb(pal["handLight"]), width=rw)
        draw.line([pBR, pSR, pT], fill=hex_rgb(pal["handShadow"]), width=rw)
        if r >= 180:
            draw.line([pBR, pSR, pT], fill=hex_rgb(pal["handLight"]), width=1)

        draw.polygon([
            (cx + int(round(ln * 0.92 * ux)), cy + int(round(ln * 0.92 * uy))),
            (cx + int(round(ln * 0.94 * ux - hw * 0.35 * rx)), cy + int(round(ln * 0.94 * uy - hw * 0.35 * ry))),
            pT,
            (cx + int(round(ln * 0.94 * ux + hw * 0.35 * rx)), cy + int(round(ln * 0.94 * uy + hw * 0.35 * ry))),
        ], fill=hex_rgb(pal["handLume"]))

    # 10. Peripheral Diamond Seconds Cursor along 0.845R track
    sang = math.radians(90 - sec * 6)
    pip_r = int(r * 0.845)
    ux, uy = math.cos(sang), -math.sin(sang)
    rx, ry = -uy, ux
    px = cx + int(round(pip_r * ux))
    py = cy + int(round(pip_r * uy))
    rad = 4.0 if r >= 180 else 2.5
    draw.polygon([
        (px + int(round(rad * ux)), py + int(round(rad * uy))),
        (px + int(round(rad * 0.7 * rx)), py + int(round(rad * 0.7 * ry))),
        (px - int(round(rad * ux)), py - int(round(rad * uy))),
        (px - int(round(rad * 0.7 * rx)), py - int(round(rad * 0.7 * ry))),
    ], fill=hex_rgb(pal["secondHand"]))

    # 11. 3-Layer Machined Center Pinion
    cap_r = max(4, int(r * 0.046))
    draw.ellipse([cx - cap_r - 1, cy - cap_r - 1, cx + cap_r + 1, cy + cap_r + 1], fill=hex_rgb(pal["border"]))
    draw.ellipse([cx - cap_r + 1, cy - cap_r + 1, cx + cap_r - 1, cy + cap_r - 1], fill=hex_rgb(pal["handLight"]))
    jr = 2 if cap_r > 4 else 1
    draw.ellipse([cx - jr, cy - jr, cx + jr, cy + jr], fill=hex_rgb(pal["secondHand"]))

    if is_mip:
        img = quantize_rgb222(img)
    return img


def main():
    out_dir = sys.argv[1] if len(sys.argv) > 1 else "preview/renders_r2"
    os.makedirs(out_dir, exist_ok=True)

    storm_day = dict(
        hour=10, minute=10, sec=36, date="TUE 15 DEC", is_day=True, solar_prog=0.35,
        cond="PT_CLOUDY", cond_lbl="P CLD", temp=14, hi=18, lo=8,
        wind_deg=315, wind_lbl="NW 18", hr=68, hr_zone=2,
        baro_num=1006, baro_dir=-2, storm=True, steps_lbl="8420 STP", step_ratio=0.84,
        bb=78, bat=84, bat_days=9, alert="STM 16h 80%",
        sectors=[
            dict(hour="13h", temp=17, precip=15, cond="CLEAR", is_day=True),
            dict(hour="16h", temp=15, precip=80, cond="STORM", is_day=True, alert=True),
            dict(hour="19h", temp=11, precip=60, cond="RAIN", is_day=False),
            dict(hour="22h", temp=9, precip=20, cond="CLOUDY", is_day=False),
        ],
    )

    alpine_clear = dict(
        hour=8, minute=42, sec=15, date="SUN 20 DEC", is_day=True, solar_prog=0.20,
        cond="CLEAR", cond_lbl="CLR", temp=2, hi=9, lo=-3,
        wind_deg=45, wind_lbl="NE 12", hr=54, hr_zone=1,
        baro_num=1024, baro_dir=1, storm=False, steps_lbl="12.4k STP", step_ratio=1.0,
        bb=94, bat=91, bat_days=12, alert="CLR",
        sectors=[
            dict(hour="11h", temp=6, precip=0, cond="CLEAR", is_day=True),
            dict(hour="14h", temp=9, precip=5, cond="PT_CLOUDY", is_day=True),
            dict(hour="17h", temp=5, precip=10, cond="PT_CLOUDY", is_day=False),
            dict(hour="20h", temp=1, precip=0, cond="CLEAR", is_day=False),
        ],
    )

    render_watch(storm_day, 454, 0, False, False).save(os.path.join(out_dir, "r2_amoled_obsidian_454.png"))
    render_watch(storm_day, 454, 0, False, True).save(os.path.join(out_dir, "r2_amoled_aod_454.png"))
    render_watch(alpine_clear, 454, 1, False, False).save(os.path.join(out_dir, "r2_amoled_alabaster_454.png"))
    render_watch(storm_day, 454, 3, False, False).save(os.path.join(out_dir, "r2_amoled_solaris_454.png"))
    render_watch(alpine_clear, 260, 1, True, False).save(os.path.join(out_dir, "r2_mip_alabaster_260.png"))
    render_watch(storm_day, 260, 0, True, False).save(os.path.join(out_dir, "r2_mip_obsidian_260.png"))

    icon = render_watch(storm_day, 260, 0, False, False).resize((65, 65), Image.Resampling.LANCZOS)
    os.makedirs("resources/drawables", exist_ok=True)
    icon.save("resources/drawables/launcher_icon.png")
    print("Rendered Round 2 frames to", out_dir)


if __name__ == "__main__":
    main()
