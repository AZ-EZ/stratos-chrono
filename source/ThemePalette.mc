import Toybox.Graphics;
import Toybox.Lang;

//! Color tokens and dual-display (AMOLED 24-bit + MIP 64-color RGB222) theme engine.
class ThemePalette {
    public var bg as Number = 0x05080F;
    public var dialRing as Number = 0x131B2B;
    public var dialInner as Number = 0x0A101D;
    public var panelBg as Number = 0x0E1626;
    public var border as Number = 0x26354D;
    public var tickMajor as Number = 0xE2E8F0;
    public var tickMinor as Number = 0x475569;
    public var textPrimary as Number = 0xF8FAFC;
    public var textSecondary as Number = 0x94A3B8;
    public var textMuted as Number = 0x7C8EA6;
    public var accentPrimary as Number = 0x38BDF8;
    public var accentSecondary as Number = 0xF59E0B;
    public var accentAlert as Number = 0xFF4D4D;
    public var accentGood as Number = 0x22C55E;
    public var handLight as Number = 0xF1F5F9;
    public var handShadow as Number = 0x64748B;
    public var handLume as Number = 0xE0F2FE;
    public var secondHand as Number = 0xFF5A36;
    public var precipColor as Number = 0x0EA5E9;
    public var solarArc as Number = 0xFBBF24;
    public var shadowCol as Number = 0x020408;
    public var isLight as Boolean = false;
    public var isMip as Boolean = false;

    function initialize(themeId as Number, mipMode as Boolean) {
        isMip = mipMode;
        if (mipMode) {
            applyMipTheme(themeId);
        } else {
            applyAmoledTheme(themeId);
        }
    }

    private function applyAmoledTheme(themeId as Number) as Void {
        if (themeId == 1) {
            // Nordic Alabaster
            isLight = true;
            bg = 0xE8EEF5;
            dialRing = 0xD5DFE9;
            dialInner = 0xF8FAFC;
            panelBg = 0xE2E8F0;
            border = 0x94A3B8;
            tickMajor = 0x0F172A;
            tickMinor = 0x94A3B8;
            textPrimary = 0x0F172A;
            textSecondary = 0x334155;
            textMuted = 0x475569;
            accentPrimary = 0x0284C7;
            accentSecondary = 0xD97706;
            accentAlert = 0xDC2626;
            accentGood = 0x16A34A;
            handLight = 0x1E293B;
            handShadow = 0x64748B;
            handLume = 0x0F172A;
            secondHand = 0xEA580C;
            precipColor = 0x0284C7;
            solarArc = 0xD97706;
            shadowCol = 0x94A3B8;
        } else if (themeId == 2) {
            // Aviation Stealth
            isLight = false;
            bg = 0x040705;
            dialRing = 0x111C15;
            dialInner = 0x09100B;
            panelBg = 0x0E1912;
            border = 0x243D2D;
            tickMajor = 0xDCFCE7;
            tickMinor = 0x3F624D;
            textPrimary = 0xECFDF5;
            textSecondary = 0x86EFAC;
            textMuted = 0x6EE7B7;
            accentPrimary = 0x4ADE80;
            accentSecondary = 0xFBBF24;
            accentAlert = 0xEF4444;
            accentGood = 0x22C55E;
            handLight = 0xDCFCE7;
            handShadow = 0x3F624D;
            handLume = 0x86EFAC;
            secondHand = 0xF59E0B;
            precipColor = 0x2DD4BF;
            solarArc = 0xFBBF24;
            shadowCol = 0x010302;
        } else if (themeId == 3) {
            // Solaris Titanium — Distinct warm smoked-bronze & champagne gold luxury identity
            isLight = false;
            bg = 0x080604;
            dialRing = 0x1D1610;
            dialInner = 0x130E0A;
            panelBg = 0x1A130D;
            border = 0x453424;
            tickMajor = 0xF5DEB3;
            tickMinor = 0x6E563D;
            textPrimary = 0xFFF8EB;
            textSecondary = 0xD6C3A5;
            textMuted = 0xA89070;
            accentPrimary = 0xE5A952;
            accentSecondary = 0xF97316;
            accentAlert = 0xFB7185;
            accentGood = 0x84CC16;
            handLight = 0xF5D799;
            handShadow = 0x8C6B38;
            handLume = 0xFFF3D6;
            secondHand = 0xFB7185;
            precipColor = 0xD97706;
            solarArc = 0xFBBF24;
            shadowCol = 0x030201;
        } else {
            // 0: Obsidian Nocturne
            isLight = false;
            bg = 0x04070D;
            dialRing = 0x121B2E;
            dialInner = 0x0A101D;
            panelBg = 0x0E1728;
            border = 0x263856;
            tickMajor = 0xE2E8F0;
            tickMinor = 0x475569;
            textPrimary = 0xF8FAFC;
            textSecondary = 0xA6B6CC;
            textMuted = 0x7C90AB;
            accentPrimary = 0x38BDF8;
            accentSecondary = 0xF59E0B;
            accentAlert = 0xFF4D4D;
            accentGood = 0x22C55E;
            handLight = 0xF1F5F9;
            handShadow = 0x64748B;
            handLume = 0xE0F2FE;
            secondHand = 0xFF5A36;
            precipColor = 0x0EA5E9;
            solarArc = 0xFBBF24;
            shadowCol = 0x020306;
        }
    }

    //! Strict 64-color RGB222 safe palette (channels strictly in {00, 55, AA, FF}).
    private function applyMipTheme(themeId as Number) as Void {
        if (themeId == 1) {
            // Nordic Alabaster MIP
            isLight = true;
            bg = 0xFFFFFF;
            dialRing = 0xAAAAAA;
            dialInner = 0xFFFFFF;
            panelBg = 0xFFFFFF;
            border = 0x555555;
            tickMajor = 0x000000;
            tickMinor = 0x555555;
            textPrimary = 0x000000;
            textSecondary = 0x000000;
            textMuted = 0x555555;
            accentPrimary = 0x0055AA;
            accentSecondary = 0xFF5500;
            accentAlert = 0xAA0000;
            accentGood = 0x00AA00;
            handLight = 0x000000;
            handShadow = 0x555555;
            handLume = 0x000000;
            secondHand = 0xFF5500;
            precipColor = 0x0055FF;
            solarArc = 0xFFAA00;
            shadowCol = 0xAAAAAA;
        } else if (themeId == 2) {
            // Aviation Stealth MIP
            isLight = false;
            bg = 0x000000;
            dialRing = 0x005500;
            dialInner = 0x000000;
            panelBg = 0x000000;
            border = 0x00AA55;
            tickMajor = 0xAAFFAA;
            tickMinor = 0x00AA55;
            textPrimary = 0xFFFFFF;
            textSecondary = 0x55FF55;
            textMuted = 0x55FF55;
            accentPrimary = 0x55FF55;
            accentSecondary = 0xFFAA00;
            accentAlert = 0xFF0000;
            accentGood = 0x00FF00;
            handLight = 0xAAFFAA;
            handShadow = 0x00AA55;
            handLume = 0xFFFFFF;
            secondHand = 0xFFAA00;
            precipColor = 0x00AAFF;
            solarArc = 0xFFAA00;
            shadowCol = 0x000000;
        } else if (themeId == 3) {
            // Solaris Titanium MIP
            isLight = false;
            bg = 0x000000;
            dialRing = 0x555500;
            dialInner = 0x000000;
            panelBg = 0x000000;
            border = 0xAA5500;
            tickMajor = 0xFFFFAA;
            tickMinor = 0xAA5500;
            textPrimary = 0xFFFFFF;
            textSecondary = 0xFFFFAA;
            textMuted = 0xAAAAAA;
            accentPrimary = 0xFFAA00;
            accentSecondary = 0xFF5500;
            accentAlert = 0xFF5555;
            accentGood = 0x55FF55;
            handLight = 0xFFFFAA;
            handShadow = 0xAA5500;
            handLume = 0xFFFFFF;
            secondHand = 0xFF5555;
            precipColor = 0xFFAA00;
            solarArc = 0xFFAA00;
            shadowCol = 0x000000;
        } else {
            // 0: Obsidian Nocturne MIP
            isLight = false;
            bg = 0x000000;
            dialRing = 0x000055;
            dialInner = 0x000000;
            panelBg = 0x000000;
            border = 0x555555;
            tickMajor = 0xFFFFFF;
            tickMinor = 0x555555;
            textPrimary = 0xFFFFFF;
            textSecondary = 0xAAAAAA;
            textMuted = 0xAAAAAA;
            accentPrimary = 0x00AAFF;
            accentSecondary = 0xFFAA00;
            accentAlert = 0xFF0000;
            accentGood = 0x00FF00;
            handLight = 0xFFFFFF;
            handShadow = 0xAAAAAA;
            handLume = 0xFFFFFF;
            secondHand = 0xFF5500;
            precipColor = 0x00AAFF;
            solarArc = 0xFFAA00;
            shadowCol = 0x000000;
        }
    }

    //! Maps temperature in Celsius to a cool-to-warm spectrum (reserves bright red/orange for storm hazards).
    function thermalColor(tempC as Float) as Number {
        if (isMip) {
            if (tempC <= 4.0) { return 0x55FFFF; }
            if (tempC <= 11.0) { return 0x00AAFF; }
            if (tempC <= 19.0) { return 0x00FFAA; }
            if (tempC <= 26.0) { return 0x55FF55; }
            return 0xFFAA00;
        }
        if (tempC <= 4.0) { return 0x67E8F9; }
        if (tempC <= 11.0) { return 0x38BDF8; }
        if (tempC <= 19.0) { return 0x34D399; }
        if (tempC <= 26.0) { return 0xA3E635; }
        return 0xFBBF24;
    }
}
