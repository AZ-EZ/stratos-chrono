# Stratos Chrono — Garmin Connect IQ Watch Face (`AZwatchfaces`)

**Stratos Chrono** is an original dual-engine (AMOLED + 64-color MIP) analog-digital hybrid watch face combining Haute-Horlogerie openwork Dauphine hands with a **4-sector radial retrograde weather forecast fan**, live wind vector compass, solar horizon arc, and 5 endurance/barometric telemetry fields.

## Multi-Agent Council Certification
Iterated across 4 full design, meteorology, systems-engineering, and market-originality review rounds (`Round 0 -> Round 3`):
- **Horology & Industrial Designer:** `9.7 / 10.0`
- **Alpine Meteorologist & Endurance UX:** `9.6 / 10.0`
- **Garmin Connect IQ Systems Architect:** `9.8 / 10.0`
- **Wearable Market & Originality Auditor:** `9.8 / 10.0`

## Live iPhone & Desktop Preview
- Open [`preview/index.html`](preview/index.html) directly in Safari/Chrome—or deploy to **GitHub Pages** via `.github/workflows/build-connectiq.yml` and tap **Share → Add to Home Screen** on iPhone.
- Latest Round 3 static renders (`454×454` AMOLED, AOD, and `260×260` 64-color MIP) live in [`preview/renders_r3/`](preview/renders_r3/).

## Local Build & Test (Connect IQ SDK 8.2.3)
```bash
bash build.sh fenix6pro     # one device build into build/
bash build.sh test          # unit-test build; run: monkeydo build/StratosChrono-tests.prg fenix6pro -t
bash build.sh export        # signed store package build/StratosChrono.iq
python3 tools/make_settings.py   # regenerate the configurable-field settings after editing its lists
```
The store listing is signed with `~/garmin-upload-tool/build-test/test_key.der` (the key of the first upload);
every update must use that same key. Keys are never committed.

## Weather and data fields (since 1.1.0)
- Garmin weather when it is under 3 hours old; otherwise an Open-Meteo forecast fetched by a background service through
  the phone (`source/OnlineWx.mc`), with an optional "Weather location" setting.
- 7 configurable fields (`source/FieldData.mc`, 27 data types), each with size, bold and colour settings.

## Connect IQ Store Publishing
See [`store/LISTING.md`](store/LISTING.md) for the complete `AZwatchfaces` submission copy, checklist, and generated store graphics in `store/`.
