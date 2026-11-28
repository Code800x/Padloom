import QtQuick
import "style"

Rectangle {
    id: surface
    radius: Theme.panelRadius; color: Theme.ink
    // Use nine patches only for the rounded mask; the illustration scales as a single image.
    BorderImage {
        anchors.fill: parent
        source: Theme.dark ? "art/prism.png" : "art/light/prism.png"
        border { left: 16; top: 16; right: 16; bottom: 16 }
    }
}
