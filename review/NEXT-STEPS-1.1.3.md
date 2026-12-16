# Stratos 1.1.3 — resume here (usage limit hit 2026-12-15 ~22:10)
Done: council review (3 agents); tools/make_weather_icons.py written and run (resources-round-*/drawables, review/weather-sheet.png) — not yet checked visually or wired in.
Left:
1. Look at review/weather-sheet.png; tune art.
2. source: load bitmaps (Rez.Drawables.Wx{H|F}{D|L}{kind}), cache hero+4 fan, clear in onHide/reloadSettings; map kind via VectorIcons.kind + night/heavy/sleet; drawBitmap centred (bitmap bottom-aligned).
3. Layout per council: 2 fields per side (F0,F1 right at y -0.12R/+0.10R; hero weather + F3 left), drop F2/F4 settings (keep properties), migrate F2->F1 / F4->F3 if empty (LayoutVer). fontFor add FONT_LARGE; field maxH small .15R / medium .23R / large .29R; time with NUMBER_MEDIUM/MILD + vector colon; hero temp NUMBER_MILD (fenix6) / LARGE (fenix8) + vector degree ring; fan temps <= .23R at r .42R.
4. Arcs: pen max(6, R*5/100), span 40 deg, both fill upward, round caps, end dot, track 0x1E2633 AMOLED / 0x555555 MIP.
5. Build all, sim check fenix6pro + fenix847mm (use simlock), tests, version 1.1.3, upload (test_key.der), store text, git push to PR branch.
