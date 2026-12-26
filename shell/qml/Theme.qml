pragma Singleton
import QtQuick

// AsahiTV design tokens, modelled on tvOS:
// - 10-foot UI: very large text and targets readable from a sofa
// - Liquid Glass materials: translucent, blurred, specular highlights
// - Focus engine: focused item expands with shadow + parallax (see AppTile)
QtObject {
    property real scale: 1.0

    // Liquid Glass palette
    property color bgDeep: "#04060c"
    property color bgMid: "#0a0f1e"
    property color glassFill: "#ffffff"
    property real glassFillOpacity: 0.10
    property real glassFillOpacityHi: 0.18
    property color glassBorder: "#ffffff"
    property real glassBorderOpacity: 0.28
    property color textPrimary: "#ffffff"
    property color textSecondary: "#c7cede"
    property color textTertiary: "#8e99b0"
    property color accent: "#2997ff"
    property color accentWarm: "#ff9f0a"

    property int radiusTile: Math.round(36 * scale)
    property int radiusCard: Math.round(28 * scale)
    property int radiusButton: Math.round(22 * scale)

    property int titleSize: Math.round(56 * scale)
    property int headingSize: Math.round(38 * scale)
    property int bodySize: Math.round(29 * scale)
    property int captionSize: Math.round(22 * scale)
    property int smallSize: Math.round(18 * scale)

    property int tileSize: Math.round(252 * scale)
    property int tileGap: Math.round(38 * scale)
    property int pagePadding: Math.round(92 * scale)

    // Wallpaper presets (Settings cycles these)
    property var wallpapers: [
        ["#04060c", "#0b1026", "#1c2f5e"],
        ["#070409", "#1c0b26", "#4a145e"],
        ["#04090a", "#0b2622", "#145e4a"],
        ["#0a0605", "#26160b", "#5e2f14"],
        ["#05070d", "#101828", "#2997ff"]
    ]
    property int wallpaperIndex: 0

    property bool glassCursorEnabled: true
    property bool reduceMotion: false
    property bool lockEnabled: false

    function animDuration(ms) { return reduceMotion ? 0 : ms; }
}
