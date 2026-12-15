# STRATOS CHRONO — Competitive Research & Architectural Specification

**Publisher:** `AZwatchfaces`  
**Platform:** Garmin Connect IQ (API Level `3.2.0+` — Dual-Engine AMOLED & Transflective MIP)  
**Target Devices:** Fenix 8 (43/47/51 AMOLED & Solar), Epix / Epix Pro (Gen 2), Forerunner 965 / 265 / 955 / 255, Venu 3 / 3S, Fenix 7 / 7X / 6 Pro / 6S, Enduro 2 / 3

---

## 1. Competitive Landscape Audit (Garmin, Polar, Suunto)

| Platform / Watch Face | Visual Paradigm | Weather Handling | Gap / Limitation |
|---|---|---|---|
| **Garmin Native (Iron Grit, Portal, Deep Sea)** | Rugged digital or classic sub-dials | Tiny 1-slot current condition + temp only | No advance multi-hour forecast on dial; low visual poetry |
| **Garmin Weathergraph / Meridian Meteo** | Digital clock + Cartesian X-Y bottom line graph | Linear temp/precip curve | Looks like a utility chart rather than a timepiece |
| **Garmin Ringcast / Analog Weather / WeatherRing** | Icons/colored sectors placed around the 12-hour clock perimeter | 12h clock-mapped icons | Forces mental clock-hour mapping; turns perimeter into cluttered rainbow icons |
| **Garmin Flyback (Kaamos)** | Haute horlogerie retrograde time hands | Small temp readout | Retrograde is used for time, not atmospheric forecasting |
| **Garmin Segment34Plus / Glance** | Retro LCD / stacked text rows | Text/numeric Open-Meteo slots | Pure utility dashboard; zero analog horology |
| **Suunto Race / Vertical** | Stark Nordic typography, marine compass rings | Single 3-hour weather complication slot or raw baro curve | Forecast limited to 3h; lacks rich multi-horizon thermal+precip encoding |
| **Polar Vantage V3 / Grit X2 Pro** | Circular widget pills on dark dial | Dedicated swipeable secondary Weather screen | Forecast requires swiping off the watch face; not glanceable |

### The Whitespace Opportunity: **STRATOS CHRONO**
No watch face unites:
1. **Haute Horlogerie Openwork Faceted Analog Hands + Recessed Digital Chrono-Aperture** (`12 o'clock`)
2. **A Lower-Hemisphere 4-Sector Radial Retrograde Meteo-Fan (`+3h`, `+6h`, `+9h`, `+12h`)** radiating geometrically from the watch center—encoding **thermal spectrum arc**, **vector weather glyph**, **exact future temperature**, and **radial cyan precipitation curtain** in one unified mechanical sector
3. **An Upper-Left Live Nowcast & Rotating Wind-Vector Compass**
4. **5 Precision Telemetry & Biometric Gauges** (Heart Rate + Z1–Z5 bar, Barometric Pressure + 6h storm trend, Daily Steps + goal arc, Body Battery, Watch Battery `%` + days remaining)
5. **Native Dual-Display Rendering** (Rich gradient/glow AMOLED + burn-in-safe `<10%` pixel AOD mode, AND crisp 64-color RGB222 dither/hatch MIP rendering).

---

## 2. Radial Geometry & Collision-Free Coordinate Blueprint

All coordinates are normalized as fractions of dial radius `R = min(W, H) / 2` centered at `(cx, cy) = (W/2, H/2)`, ensuring pixel-crisp scaling from `240×240` MIP up to `454×454` AMOLED:

- **Bezel Chapter Ring (`0.90R – 0.99R`):**
  - 60 precision minute ticks + 12 faceted hour batons (`0.88R – 0.96R`), with twin luminous batons at `12` and subtle triangular index markers at `3, 6, 9`.
  - **Solar Daylight Arc (`0.97R`):** Thin golden daylight sweep from sunrise angle to sunset angle across the upper perimeter, plus live sun/moon position pip!
- **Top Chrono Bridge (`y = cy - 0.62R` to `cy - 0.34R`, centered at `cx`):**
  - Crisp digital `HH:MM` (`0.22R` font height) + `DAY DD` (`TUE 15`) + AM/PM or 24h micro-tag.
  - Flanked symmetrically at `~10:30` and `~1:30` along the inner chapter rim by subtle curved **Body Battery (`BB`)** and **Watch Battery (`BT`)** arc gauges (`0.81R – 0.86R`, `38°` span each).
- **Left Telemetry Stage — Live Weather Nowcast (`x ≈ cx - 0.45R`, `y ≈ cy - 0.08R`):**
  - Custom layered vector weather illustration (`Sun + Corona`, `Volumetric Cloud`, `Rain`, `Storm`, `Snow`, `Fog`)
  - Hero Current Temperature (`14°`) + `HI 19° / LO 8°` + `FL 12°`
  - Live **Wind Vector Compass Micro-Dial** (`NW 18` + rotating directional arrow pointing along `windBearing`).
- **Right Telemetry Stage — Active Biometrics & Barometer (`x ≈ cx + 0.45R`, `y ≈ cy - 0.08R`):**
  - **Heart Rate (`68` BPM)** + 5-segment `Z1–Z5` color indicator bar
  - **Barometric Pressure (`1014` hPa)** + 6h delta chevron (`+2` / `-4 ! STORM`)
  - **Daily Steps (`8.4k`)** + proportional progress bar
- **Lower Retrograde Meteo-Fan (`r = 0.28R – 0.84R`, spanning `202°` to `338°` — a `136°` symmetric lower amphitheater centered at `270°` / 6 o'clock!):**
  - Divided cleanly into **4 equal `34°` radial sectors**: `+3h`, `+6h`, `+9h`, `+12h` (configurable to `+2h/+4h/+6h/+8h`).
  - **Outer Rim (`0.79R – 0.84R`):** Thermal color-coded arc segment per sector (icy cyan → emerald → amber → coral) + crisp hour label (`13h`, `16h`, `19h`, `22h`) just outside at `0.89R` or inside at `0.73R`.
  - **Middle Wedge (`0.49R – 0.72R`):** Vector weather icon + bold sector temperature (`16°`).
  - **Inner Wedge (`0.30R – 0.47R`):** Radial precipitation curtain fill (`0–100%` cyan/cobalt wedge proportional to `precipitationChance`) + `%` readout when `>= 20%`.
  - **Highlight Frame:** Sector with highest storm/rain risk (`>= 60%`) or temperature inflection receives a crisp accent rim!
- **Central Faceted Skeleton Hands (`cx, cy`):**
  - **Hour Hand (`0.54R`):** Two-tone split faceted sword blade (`left` bright metallic, `right` shaded slate) with an **openwork skeleton slot (`0.14R – 0.38R`)** so underlying digital/fan elements remain legible!
  - **Minute Hand (`0.82R`):** Long faceted skeleton lancet with luminous Super-LumiNova tip and openwork center channel.
  - **Second Hand (`0.88R`, counterweight `-0.18R`):** Razor-thin accent sweep hand (active on high-power wake / 1Hz `onPartialUpdate` on MIP; hidden in AMOLED AOD).
  - **Center Arbor Cap (`0.055R`):** Machined concentric jewel/titanium pin.

---

## 3. Themes & Display Adaptation

1. **Obsidian Nocturne** (Default AMOLED): `#06090F` deep void dial, `#EBF3FF` brushed titanium, `#38BDF8` ice cyan, `#F59E0B` solar amber, `#FF5A36` chrono vermilion.
2. **Nordic Alabaster** (Daylight / MIP showcase): `#F8FAFC` / `#FFFFFF` crisp chalk dial, `#0F172A` obsidian ink, `#0284C7` fjord blue, `#EA580C` expedition orange.
3. **Aviation Stealth**: `#0B0F0C` matte cockpit black, `#4ADE80` night-vision phosphor, `#FBBF24` amber cautions.
4. **Solaris Titanium**: `#0C1222` midnight navy, `#E2C275` champagne gold hands, `#60A5FA` sky azure, `#FB7185` dusk rose.

### AMOLED Always-On Display (AOD) Mode
- Enters low-power burn-in-safe mode when `isSleeping == true` on AMOLED (`requiresBurnInProtection`):
  - Drops background & fills to pure `#000000` (0% pixel power).
  - Renders hollow 1px skeleton hour & minute outlines + subtle dim `HH:MM` + faint 12-hour bezel pips + compact 1-line weather summary (`14° · 16h RAIN 70%`) keeping active lit pixel area `< 8%`.
  - Applies deterministic `(x, y)` pixel-shift cycle (`±2px` per minute) to eliminate OLED burn-in.
