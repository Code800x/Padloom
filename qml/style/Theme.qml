pragma Singleton
import QtQuick

QtObject {
    property bool dark: true
    readonly property int panelRadius: 12
    readonly property int cardRadius: 8
    readonly property int controlRadius: 6
    readonly property int insetRadius: 4
    readonly property color primaryText: dark ? "#211633" : "#ffffff"
    readonly property color primaryBorder: dark ? "#bba2e6" : "#7350a5"
    readonly property color primaryHover: dark ? "#dfccff" : "#7650ad"
    readonly property color primaryPressed: dark ? "#bc9ee6" : "#5d388b"
    readonly property color ink: dark ? "#0b0a0d" : "#ffffff"
    readonly property color text: dark ? "#faf8ff" : "#231e2b"
    readonly property color secondary: dark ? "#d3cedb" : "#504759"
    readonly property color muted: dark ? "#b7afc1" : "#6b6173"
    readonly property color surface: dark ? "#211e25" : "#fbf9fd"
    readonly property color field: dark ? "#18161b" : "#ffffff"
    readonly property color hover: dark ? "#343039" : "#eee8f5"
    readonly property color stroke: dark ? "#534b5b" : "#cfc8d6"
    readonly property color faint: dark ? "#39343e" : "#e5dfeb"
    readonly property color accent: dark ? "#c4a9ff" : "#7144a8"
    readonly property color signalColor: dark ? "#e1c8ff" : "#69409a"
    readonly property color selection: dark ? "#403149" : "#eee3fa"
    readonly property color focus: dark ? "#e3cbff" : "#69369d"
    readonly property color panel: dark ? "#db151417" : "#eaffffff"
    readonly property color chrome: dark ? "#db100f12" : "#e8ffffff"
    readonly property color panelBorder: dark ? "#78574f60" : "#ded8e4"
    readonly property color backgroundStart: dark ? "#19151d" : "#f7f2fa"
    readonly property color backgroundEnd: dark ? "#070708" : "#ffffff"
    readonly property color buttonStart: dark ? "#302b34" : "#ffffff"
    readonly property color buttonEnd: dark ? "#221f25" : "#f7f3fa"
    readonly property color primaryStart: dark ? "#c7acff" : "#68429d"
    readonly property color primaryEnd: dark ? "#dac5fa" : "#7855a7"
    readonly property color warm: dark ? "#ffd2a1" : "#805019"
    readonly property color errorText: dark ? "#ffb3ab" : "#9e3331"
}
