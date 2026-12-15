# Garmin Connect IQ Store Listing — Stratos Chrono

**Developer / Publisher Account:** `AZwatchfaces`  
**App Type:** Watch Face  
**Category:** Weather / Sport & Fitness / Analog-Digital Hybrid  
**Supported API Level:** `3.2.0+` (AMOLED + MIP Dual-Engine)

---

## Short Description (Store Tagline)
Luxury openwork Dauphine hybrid watch face featuring a 4-sector radial retrograde weather forecast fan, live wind compass, and 5 endurance telemetry gauges.

## Full Store Description
**Stratos Chrono** by **AZwatchfaces** unites Haute-Horlogerie skeleton mechanics with alpine meteorology and endurance telemetry—crafted natively for both vibrant Garmin AMOLED displays (Fenix 8, Epix Pro, Forerunner 965/265, Venu 3) and crisp sunlight-readable MIP watches (Fenix 7/6 Pro, Forerunner 955/255, Enduro 3).

### Signature Features
- **4-Sector Radial Retrograde Meteo-Fan (`+3h / +6h / +9h / +12h` or `+2h/+4h/+6h/+8h`):** Glance downward at four geometrically aligned sectors encoding future temperature (cool-to-warm spectrum rim), vector weather condition, exact temperature, radial precipitation curtain, and exclusive vermilion storm-hazard highlighting.
- **Live Weather Nowcast & Circular Wind Compass:** Instant current temperature, weather condition, daily Hi/Lo, and a true directional wind vector compass (`N/NE/E/...` + speed in `km/h`, `mph`, `m/s`, or `knots`).
- **Openwork Hollow-Tipped Dauphine Hands + Split-Bracket Chrono Aperture:** Ultra-sleek faceted skeleton frames stay transparent over dial readouts while recessed avionics corner brackets frame crisp digital `HH:MM` and `DAY DD MMM`.
- **5 Endurance & Atmospheric Fields:**
  1. **Heart Rate + Zone (`Z1–Z5`)** with color-coded 5-segment zone bar
  2. **Barometric Pressure (`hPa`) + 6h Trend & `! STORM` Drop Alert** (`<= -3.5 hPa / 6h`)
  3. **Daily Steps + Goal Progress Bar**
  4. **Body Battery (`BB`)** curved upper-left reserve arc
  5. **Watch Battery (`%` + Estimated Days)** curved upper-right reserve arc
- **Solar Horizon Daylight Arc:** Sunrise-to-sunset orbital progress across the upper chapter bezel.
- **Peripheral Diamond Seconds Cursor (`0.845R`):** Glides smoothly without cutting across dial text; power-budgeted 1Hz `onPartialUpdate` on MIP watches.
- **AMOLED Burn-In Safe AOD:** `< 8%` lit pixel area with multi-axis per-minute pixel shifting and compact storm/baro alert readout.
- **4 Curated Themes:** *Obsidian Nocturne*, *Nordic Alabaster*, *Aviation Stealth*, and *Solaris Titanium*.

---

## Store Submission Checklist (`apps.garmin.com/developer`)
1. Generate / locate your Garmin Developer Key (`developer_key.der`).
2. Compile signed release bundle:
   ```bash
   monkeyc -e -f monkey.jungle -o bin/StratosChrono.iq -y developer_key.der -l 3
   ```
3. Run unit tests against target device simulator:
   ```bash
   monkeyc -f monkey.jungle -d fenix847mm -o bin/StratosChrono-test.prg -y developer_key.der -t
   ```
4. Sign in to **Garmin Connect IQ Developer Portal** under **AZwatchfaces**.
5. Upload `bin/StratosChrono.iq`, cover image `store/cover_500.png`, and screenshots `store/screenshot_*.png`.
6. Paste descriptions above and submit for Garmin store approval.
