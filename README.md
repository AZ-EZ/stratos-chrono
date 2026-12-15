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

## Local Build & Test (Garmin Connect IQ SDK `3.2.0+`)
```bash
# Run unit tests
monkeyc -f monkey.jungle -d fenix847mm -o bin/StratosChrono-test.prg -y developer_key.der -t

# Build single device binary
monkeyc -f monkey.jungle -d fenix847mm -o bin/StratosChrono.prg -y developer_key.der -l 3

# Export universal .iq store package for AZwatchfaces
monkeyc -e -f monkey.jungle -o bin/StratosChrono.iq -y developer_key.der -l 3
```

## Connect IQ Store Publishing
See [`store/LISTING.md`](store/LISTING.md) for the complete `AZwatchfaces` submission copy, checklist, and generated store graphics in `store/`.
