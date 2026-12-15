import QtQuick
import QtQuick.Controls

// The app's one button shape: filled for the main action or a selected
// choice, outlined for the rest.
Button {
    id: button
    property color tint: theme.accent
    property bool filled: false

    readonly property color inkColor:
        0.2126 * tint.r + 0.7152 * tint.g + 0.0722 * tint.b > 0.5 ? "#0e0e10" : "#ffffff"

    focusPolicy: Qt.NoFocus
    implicitHeight: 36
    implicitWidth: Math.ceil(label.implicitWidth) + leftPadding + rightPadding
    topInset: 0
    bottomInset: 0
    topPadding: 0
    bottomPadding: 0
    leftPadding: 16
    rightPadding: 16
    font.pixelSize: 13
    font.weight: filled ? Font.Bold : Font.Medium

    contentItem: Text {
        id: label
        text: button.text
        font: button.font
        color: button.filled ? button.inkColor : button.hovered ? "#f2f3f5" : "#b4b8c0"
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }
    background: Rectangle {
        radius: Math.min(theme.radius, height / 2)
        color: button.filled ? Qt.darker(button.tint, button.down ? 1.2 : button.hovered ? 1.08 : 1)
             : button.down ? "#2a2c33" : button.hovered ? "#1c1d22" : "transparent"
        border.width: button.filled ? 0 : 1
        border.color: "#2a2c33"
    }
    HoverHandler { cursorShape: Qt.PointingHandCursor }
}
