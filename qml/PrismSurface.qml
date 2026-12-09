import QtQuick
import "style"

Rectangle {
    radius: Theme.panelRadius
    border.color: Theme.panelBorder
    gradient: Gradient {
        orientation: Gradient.Horizontal
        GradientStop { position: 0; color: Theme.ink }
        GradientStop { position: 0.38; color: Theme.surface }
        GradientStop { position: 1; color: Theme.panel }
    }
}
