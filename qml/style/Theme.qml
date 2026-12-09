pragma Singleton
import QtQuick

QtObject {
    property bool dark: true
    property bool motionEnabled: !Qt.application.arguments.includes("--reduce-motion")
    readonly property int quickMotion: motionEnabled ? 110 : 0
    readonly property int standardMotion: motionEnabled ? 180 : 0
    readonly property int dialogMotion: motionEnabled ? 220 : 0
    readonly property int panelRadius: 20
    readonly property int cardRadius: 14
    readonly property int controlRadius: 10
    readonly property int insetRadius: 8
    readonly property color primaryText: dark ? "#170d2a" : "#ffffff"
    readonly property color primaryBorder: dark ? "#cbb0ff" : "#6840bc"
    readonly property color primaryHover: dark ? "#e3d0ff" : "#7446c9"
    readonly property color primaryPressed: dark ? "#ad8eea" : "#513092"
    readonly property color ink: dark ? "#110d19" : "#f2eff9"
    readonly property color text: dark ? "#f6f0ff" : "#241a37"
    readonly property color secondary: dark ? "#d4c8e4" : "#514763"
    readonly property color muted: dark ? "#b3a5c7" : "#665b78"
    readonly property color surface: dark ? "#261b35" : "#f2ebfc"
    readonly property color field: dark ? "#151020" : "#fdfaff"
    readonly property color hover: dark ? "#342448" : "#ebe2f8"
    readonly property color stroke: dark ? "#504062" : "#cbbde1"
    readonly property color faint: dark ? "#332642" : "#e2d9f0"
    readonly property color accent: dark ? "#d4b6ff" : "#6438b4"
    readonly property color signalColor: dark ? "#dabfff" : "#7042bd"
    readonly property color selection: dark ? "#3b2658" : "#eadcff"
    readonly property color focus: dark ? "#e5ccff" : "#6438b4"
    readonly property color panel: dark ? "#1b1426" : "#fcf9ff"
    readonly property color chrome: dark ? "#110d19" : "#f8f4fc"
    readonly property color panelBorder: dark ? "#2e233e" : "#ddd2ed"
    readonly property color buttonStart: dark ? "#322343" : "#fdfaff"
    readonly property color buttonEnd: dark ? "#281c37" : "#f4edfc"
    readonly property color primaryStart: dark ? "#d7bdff" : "#7040bf"
    readonly property color primaryEnd: dark ? "#b497f2" : "#582c9f"
    readonly property color warm: dark ? "#ffd0a1" : "#85501c"
    readonly property color errorText: dark ? "#ffb9c1" : "#a43445"
    readonly property color canvasEdge: dark ? "#1a1227" : "#eae0f8"
}
