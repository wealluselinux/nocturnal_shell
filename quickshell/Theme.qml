pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: theme
    property bool lightMode: false
    property bool liquidGlass: false
    property bool weatherEffects: false
    property string themeStyle: "nocturnal" // "nocturnal" | "material3"
    readonly property bool isM3: themeStyle === "material3"

    property color accent: "#c9b8ff"
    property color bg: lightMode ? "#f3f1fa" : "#12131a"
    property real panelOpacity: 0.85
    property int shapeRadius: 12

    function _clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)) }
    function _wrapHue(h) { return ((h % 1.0) + 1.0) % 1.0 }
    function _seedHue() { var h = theme.accent.hslHue; return (isNaN(h) || h < 0) ? 0.72 : h }
    function _seedSat() { var s = theme.accent.hslSaturation; return (isNaN(s) || s < 0.08) ? 0.45 : s }

    readonly property real _h: _seedHue()
    readonly property real _s: _seedSat()
    readonly property real _secH: _wrapHue(_h + 0.03)
    readonly property real _terH: _wrapHue(_h + 0.16)

    // Material Design 3 HCT-calibrated tonal roles derived from accent seed
    readonly property color m3Primary: lightMode ? Qt.hsla(_h, _clamp(_s, 0.45, 0.72), 0.42, 1.0) : Qt.hsla(_h, _clamp(_s, 0.55, 0.85), 0.80, 1.0)
    readonly property color m3OnPrimary: lightMode ? "#FFFFFF" : Qt.hsla(_h, _clamp(_s, 0.50, 0.75), 0.22, 1.0)
    readonly property color m3PrimaryContainer: lightMode ? Qt.hsla(_h, _clamp(_s, 0.65, 0.92), 0.91, 1.0) : Qt.hsla(_h, _clamp(_s, 0.45, 0.65), 0.34, 1.0)
    readonly property color m3OnPrimaryContainer: lightMode ? Qt.hsla(_h, _clamp(_s, 0.55, 0.80), 0.18, 1.0) : Qt.hsla(_h, _clamp(_s, 0.60, 0.90), 0.91, 1.0)

    readonly property color m3Secondary: lightMode ? Qt.hsla(_secH, 0.18, 0.40, 1.0) : Qt.hsla(_secH, 0.25, 0.78, 1.0)
    readonly property color m3OnSecondary: lightMode ? "#FFFFFF" : Qt.hsla(_secH, 0.24, 0.22, 1.0)
    readonly property color m3SecondaryContainer: lightMode ? Qt.hsla(_secH, 0.45, 0.91, 1.0) : Qt.hsla(_secH, 0.20, 0.31, 1.0)
    readonly property color m3OnSecondaryContainer: lightMode ? Qt.hsla(_secH, 0.30, 0.16, 1.0) : Qt.hsla(_secH, 0.45, 0.90, 1.0)

    readonly property color m3Tertiary: lightMode ? Qt.hsla(_terH, 0.30, 0.41, 1.0) : Qt.hsla(_terH, 0.52, 0.80, 1.0)
    readonly property color m3OnTertiary: lightMode ? "#FFFFFF" : Qt.hsla(_terH, 0.40, 0.22, 1.0)
    readonly property color m3TertiaryContainer: lightMode ? Qt.hsla(_terH, 0.75, 0.92, 1.0) : Qt.hsla(_terH, 0.32, 0.31, 1.0)
    readonly property color m3OnTertiaryContainer: lightMode ? Qt.hsla(_terH, 0.45, 0.16, 1.0) : Qt.hsla(_terH, 0.70, 0.91, 1.0)

    readonly property color m3Error: lightMode ? "#B3261E" : "#F2B8B5"
    readonly property color m3OnError: lightMode ? "#FFFFFF" : "#601410"
    readonly property color m3ErrorContainer: lightMode ? "#F9DEDC" : "#8C1D18"
    readonly property color m3OnErrorContainer: lightMode ? "#410E0B" : "#F9DEDC"

    readonly property color m3Surface: lightMode ? Qt.hsla(_h, 0.45, 0.98, 1.0) : Qt.hsla(_h, 0.14, 0.08, 1.0)
    readonly property color m3SurfaceContainerLowest: lightMode ? "#FFFFFF" : Qt.hsla(_h, 0.16, 0.06, 1.0)
    readonly property color m3SurfaceContainerLow: lightMode ? Qt.hsla(_h, 0.35, 0.96, 1.0) : Qt.hsla(_h, 0.12, 0.11, 1.0)
    readonly property color m3SurfaceContainer: lightMode ? Qt.hsla(_h, 0.32, 0.94, 1.0) : Qt.hsla(_h, 0.13, 0.135, 1.0)
    readonly property color m3SurfaceContainerHigh: lightMode ? Qt.hsla(_h, 0.25, 0.92, 1.0) : Qt.hsla(_h, 0.12, 0.175, 1.0)
    readonly property color m3SurfaceContainerHighest: lightMode ? Qt.hsla(_h, 0.20, 0.89, 1.0) : Qt.hsla(_h, 0.11, 0.22, 1.0)
    readonly property color m3OnSurface: lightMode ? Qt.hsla(_h, 0.12, 0.12, 1.0) : Qt.hsla(_h, 0.14, 0.90, 1.0)
    readonly property color m3OnSurfaceVariant: lightMode ? Qt.hsla(_h, 0.12, 0.30, 1.0) : Qt.hsla(_h, 0.14, 0.78, 1.0)
    readonly property color m3Outline: lightMode ? Qt.hsla(_h, 0.08, 0.48, 1.0) : Qt.hsla(_h, 0.08, 0.58, 1.0)
    readonly property color m3OutlineVariant: lightMode ? Qt.hsla(_h, 0.12, 0.79, 1.0) : Qt.hsla(_h, 0.10, 0.30, 1.0)

    readonly property real effectiveOpacity: liquidGlass ? Math.min(panelOpacity, lightMode ? 0.42 : 0.32) : panelOpacity
    readonly property color panelBg: liquidGlass
        ? (isM3
            ? Qt.rgba(m3SurfaceContainer.r, m3SurfaceContainer.g, m3SurfaceContainer.b, effectiveOpacity)
            : Qt.rgba(lightMode ? 0.96 : 0.14, lightMode ? 0.96 : 0.16, lightMode ? 1.0 : 0.24, effectiveOpacity))
        : (isM3
            ? Qt.rgba(m3Surface.r, m3Surface.g, m3Surface.b, Math.min(1.0, Math.max(0.94, panelOpacity)))
            : Qt.rgba(bg.r, bg.g, bg.b, panelOpacity))
    readonly property color text: isM3 ? m3OnSurface : (lightMode ? "#181924" : "#e6e1ff")
    readonly property color textMuted: isM3 ? m3OnSurfaceVariant : (lightMode ? "#5c5a72" : "#b8b3d6")
    readonly property color surface: liquidGlass
        ? (lightMode ? "#38ffffff" : "#26ffffff")
        : (isM3 ? m3SurfaceContainerHigh : (lightMode ? "#14000000" : "#14ffffff"))
    readonly property color border: liquidGlass
        ? (lightMode ? "#78ffffff" : "#4dffffff")
        : (isM3 ? m3OutlineVariant : (lightMode ? "#24000000" : "#22ffffff"))
    readonly property int borderWidth: (isM3 && !liquidGlass) ? 0 : 1
    readonly property color splashBg: isM3 ? m3Surface : (lightMode ? "#f3f1fa" : "#08090e")

    // Unified adaptive semantic tokens
    readonly property color primary: isM3 ? m3Primary : accent
    readonly property color onPrimary: isM3 ? m3OnPrimary : (lightMode ? "#ffffff" : "#12131a")
    readonly property color primaryContainer: isM3 ? m3PrimaryContainer : Qt.rgba(accent.r, accent.g, accent.b, 0.22)
    readonly property color onPrimaryContainer: isM3 ? m3OnPrimaryContainer : text
    readonly property color secondaryContainer: isM3 ? m3SecondaryContainer : Qt.rgba(accent.r, accent.g, accent.b, 0.22)
    readonly property color onSecondaryContainer: isM3 ? m3OnSecondaryContainer : text
    readonly property color tertiary: isM3 ? m3Tertiary : accent
    readonly property color tertiaryContainer: isM3 ? m3TertiaryContainer : surface
    readonly property color onTertiaryContainer: isM3 ? m3OnTertiaryContainer : text
    readonly property color errorColor: isM3 ? m3Error : "#f38ba8"
    readonly property color errorContainer: isM3 ? m3ErrorContainer : "#33f38ba8"
    readonly property color onErrorContainer: isM3 ? m3OnErrorContainer : "#f38ba8"
    readonly property color surfaceLow: isM3 ? m3SurfaceContainerLow : surface
    readonly property color surfaceMid: isM3 ? m3SurfaceContainer : surface
    readonly property color surfaceHigh: isM3 ? m3SurfaceContainerHigh : surface
    readonly property color surfaceHighest: isM3 ? m3SurfaceContainerHighest : surface

    // Typography, shape, and motion tokens
    readonly property string uiFont: isM3 ? "Google Sans Flex" : "JetBrainsMono Nerd Font"
    readonly property string monoFont: "JetBrainsMono Nerd Font"
    readonly property int panelRadius: isM3 ? 28 : shapeRadius
    readonly property int cardRadius: isM3 ? 20 : 14
    readonly property int itemRadius: isM3 ? 16 : 10
    readonly property int fabRadius: isM3 ? 16 : 12
    readonly property int animDuration: isM3 ? 240 : 170

    property string themePreset: "Nocturnal"
    property string wallpaper: ""
    property bool blurEnabled: true
    property int rounding: 14
    readonly property int effectiveRounding: isM3 ? Math.max(rounding, 18) : rounding
    property bool gameMode: false
    property var gameModeSaved: ({})
    property bool dockEnabled: true
    property bool widgetsEnabled: true
    property bool widgetClock: true
    property bool widgetAnalog: true
    property bool widgetMusic: true
    property bool widgetSound: true
    property bool widgetPhoto: true
    property bool widgetQuote: true
    property string widgetPhotoPath: ""
    property bool dockAutoHide: false
    property bool cavaEnabled: false
    property bool fastfetchLogo: false
    property bool use24h: false
    property int volumeLimit: 100
    property string barPosition: "top"
    property string dockPosition: "middle"
    property string launcherPosition: "middle"
    property var rightPillOrder: ["wifi", "stats", "battery", "volume"]
    property var enabledMods: []
    property var pinnedIds: []

    function formatHour(date, is24) {
        var h = date.getHours()
        if (is24) return (h < 10 ? "0" : "") + h
        var h12 = h % 12
        if (h12 === 0) h12 = 12
        return (h12 < 10 ? "0" : "") + h12
    }

    function formatMinute(date) {
        var m = date.getMinutes()
        return (m < 10 ? "0" : "") + m
    }

    function formatAmPm(date) {
        return date.getHours() >= 12 ? "PM" : "AM"
    }

    function formatClock(date, is24, includeAmPm) {
        var h = date.getHours()
        var m = formatMinute(date)
        if (is24) return (h < 10 ? "0" : "") + h + ":" + m
        var h12 = h % 12
        if (h12 === 0) h12 = 12
        return h12 + ":" + m + (includeAmPm === false ? "" : (" " + (h >= 12 ? "PM" : "AM")))
    }

    function toggleGameMode() {
        if (!theme.gameMode) {
            theme.gameModeSaved = {
                liquidGlass: theme.liquidGlass,
                weatherEffects: theme.weatherEffects,
                cavaEnabled: theme.cavaEnabled,
                blurEnabled: theme.blurEnabled
            }
            theme.gameMode = true
            theme.liquidGlass = false
            theme.weatherEffects = false
            theme.cavaEnabled = false
            theme.blurEnabled = false
        } else {
            theme.gameMode = false
            var s = theme.gameModeSaved || {}
            if (s.liquidGlass) theme.liquidGlass = true
            if (s.weatherEffects) theme.weatherEffects = true
            if (s.cavaEnabled) theme.cavaEnabled = true
            if (s.blurEnabled) theme.blurEnabled = true
            theme.gameModeSaved = {}
        }
        theme.save()
    }

    FileView {
        id: settingsFile
        path: Qt.resolvedUrl("settings.json")
        preload: true
        printErrors: false
        onLoaded: {
            try {
                var data = JSON.parse(text())
                if (data.lightMode !== undefined) theme.lightMode = data.lightMode
                if (data.liquidGlass !== undefined) theme.liquidGlass = data.liquidGlass
                if (data.weatherEffects !== undefined) theme.weatherEffects = data.weatherEffects
                if (data.themeStyle) theme.themeStyle = data.themeStyle
                if (data.accent) theme.accent = data.accent
                if (data.themePreset) theme.themePreset = data.themePreset
                if (data.wallpaper) theme.wallpaper = data.wallpaper
                if (data.panelOpacity !== undefined) theme.panelOpacity = data.panelOpacity
                if (data.shapeRadius !== undefined) theme.shapeRadius = data.shapeRadius
                if (data.blurEnabled !== undefined) theme.blurEnabled = data.blurEnabled
                if (data.rounding !== undefined) theme.rounding = data.rounding
                if (data.gameMode !== undefined) theme.gameMode = data.gameMode
                if (data.gameModeSaved && typeof data.gameModeSaved === "object") theme.gameModeSaved = data.gameModeSaved
                if (data.dockEnabled !== undefined) theme.dockEnabled = data.dockEnabled
                if (data.widgetsEnabled !== undefined) theme.widgetsEnabled = data.widgetsEnabled
                if (data.widgetClock !== undefined) theme.widgetClock = data.widgetClock
                if (data.widgetAnalog !== undefined) theme.widgetAnalog = data.widgetAnalog
                if (data.widgetMusic !== undefined) theme.widgetMusic = data.widgetMusic
                if (data.widgetSound !== undefined) theme.widgetSound = data.widgetSound
                if (data.widgetPhoto !== undefined) theme.widgetPhoto = data.widgetPhoto
                if (data.widgetQuote !== undefined) theme.widgetQuote = data.widgetQuote
                if (data.widgetPhotoPath !== undefined) theme.widgetPhotoPath = data.widgetPhotoPath
                if (data.dockAutoHide !== undefined) theme.dockAutoHide = data.dockAutoHide
                if (data.cavaEnabled !== undefined) theme.cavaEnabled = data.cavaEnabled
                if (data.fastfetchLogo !== undefined) theme.fastfetchLogo = data.fastfetchLogo
                if (data.use24h !== undefined) theme.use24h = data.use24h
                if (data.volumeLimit !== undefined) theme.volumeLimit = data.volumeLimit
                if (data.barPosition) theme.barPosition = data.barPosition
                if (data.dockPosition) theme.dockPosition = data.dockPosition
                if (data.launcherPosition) theme.launcherPosition = data.launcherPosition
                if (Array.isArray(data.rightPillOrder)) theme.rightPillOrder = data.rightPillOrder
                if (Array.isArray(data.enabledMods)) theme.enabledMods = data.enabledMods
                syncKitty()
            } catch (e) {}
        }
    }

    FileView {
        id: pinnedFile
        path: Qt.resolvedUrl("pinned.json")
        preload: true
        printErrors: false
        onLoaded: {
            try {
                var parsed = JSON.parse(text())
                if (Array.isArray(parsed)) theme.pinnedIds = parsed
            } catch (e) {
                theme.pinnedIds = []
            }
        }
    }

    function reloadPinned() {
        pinnedFile.reload()
    }

    function syncKitty() {
        var m = theme.lightMode ? "light" : "dark"
        Quickshell.execDetached([
            Quickshell.env("HOME") + "/nocturnal/bin/sync-kitty",
            theme.primary.toString(),
            m,
            theme.themePreset,
            theme.liquidGlass ? "true" : "false",
            String(theme.panelOpacity)
        ])
    }

    function syncApps() {
        var m = theme.lightMode ? "light" : "dark"
        syncKitty()
        Quickshell.execDetached([Quickshell.env("HOME") + "/nocturnal/bin/sync-dolphin", theme.primary.toString()])
        Quickshell.execDetached([Quickshell.env("HOME") + "/nocturnal/bin/sync-fastfetch", theme.fastfetchLogo ? "on" : "off", m])
        if (theme.gameMode) {
            Quickshell.execDetached(["hyprctl", "--batch", "keyword decoration:blur:enabled false; keyword decoration:rounding 0; keyword animations:enabled false"])
        } else if (theme.liquidGlass) {
            Quickshell.execDetached(["hyprctl", "--batch", "keyword decoration:blur:enabled true; keyword decoration:blur:size 7; keyword decoration:blur:passes 3; keyword decoration:blur:xray false; keyword decoration:rounding " + theme.effectiveRounding])
        } else {
            Quickshell.execDetached(["hyprctl", "--batch", "keyword decoration:blur:enabled " + (theme.blurEnabled ? "true" : "false") + "; keyword decoration:blur:size 4; keyword decoration:blur:passes 2; keyword decoration:blur:xray true; keyword decoration:rounding " + theme.effectiveRounding])
        }
    }

    function save() {
        settingsFile.setText(JSON.stringify({
            lightMode: theme.lightMode,
            liquidGlass: theme.liquidGlass,
            weatherEffects: theme.weatherEffects,
            themeStyle: theme.themeStyle,
            accent: theme.accent.toString(),
            themePreset: theme.themePreset,
            wallpaper: theme.wallpaper,
            panelOpacity: theme.panelOpacity,
            shapeRadius: theme.shapeRadius,
            blurEnabled: theme.blurEnabled,
            rounding: theme.rounding,
            gameMode: theme.gameMode,
            gameModeSaved: theme.gameModeSaved,
            dockEnabled: theme.dockEnabled,
            widgetsEnabled: theme.widgetsEnabled,
            widgetClock: theme.widgetClock,
            widgetAnalog: theme.widgetAnalog,
            widgetMusic: theme.widgetMusic,
            widgetSound: theme.widgetSound,
            widgetPhoto: theme.widgetPhoto,
            widgetQuote: theme.widgetQuote,
            widgetPhotoPath: theme.widgetPhotoPath,
            dockAutoHide: theme.dockAutoHide,
            cavaEnabled: theme.cavaEnabled,
            fastfetchLogo: theme.fastfetchLogo,
            use24h: theme.use24h,
            volumeLimit: theme.volumeLimit,
            barPosition: theme.barPosition,
            dockPosition: theme.dockPosition,
            launcherPosition: theme.launcherPosition,
            rightPillOrder: theme.rightPillOrder,
            enabledMods: theme.enabledMods
        }))
        syncApps()
    }

    function isModEnabled(modId) {
        return theme.enabledMods.indexOf(modId) >= 0
    }

    function toggleMod(modId) {
        var next = theme.enabledMods.slice()
        var idx = next.indexOf(modId)
        if (idx >= 0) next.splice(idx, 1)
        else next.push(modId)
        theme.enabledMods = next
        save()
    }

    function moveRightPill(idx, delta) {
        var next = theme.rightPillOrder.slice()
        var target = idx + delta
        if (target < 0 || target >= next.length) return
        var tmp = next[idx]
        next[idx] = next[target]
        next[target] = tmp
        theme.rightPillOrder = next
        save()
    }

    function isPinned(appId) {
        return theme.pinnedIds.indexOf(appId) >= 0
    }

    function togglePin(appId) {
        var next = theme.pinnedIds.slice()
        var idx = next.indexOf(appId)
        if (idx >= 0) next.splice(idx, 1)
        else next.push(appId)
        theme.pinnedIds = next
        pinnedFile.setText(JSON.stringify(next))
    }
}
