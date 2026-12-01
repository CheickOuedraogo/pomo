import QtQuick
import QtQuick.Layouts

Rectangle {
    id: help
    signal closed()
    color: Qt.rgba(0.05, 0.05, 0.06, 0.94)

    MouseArea { anchors.fill: parent; onClicked: help.closed() }

    GridLayout {
        anchors.centerIn: parent
        columns: 2
        columnSpacing: 28
        rowSpacing: 12

        Repeater {
            model: [
                ["Space", qsTr("Start, pause, or start the next session")],
                ["R", qsTr("Stop and restart the current phase")],
                ["S", qsTr("Skip to the next phase")],
                ["1 – 9", qsTr("Pick a routine")],
                ["I", qsTr("Image mode")],
                ["← →", qsTr("Previous or next picture")],
                ["P", qsTr("Pin the picture")],
                ["H", qsTr("History")],
                [",", qsTr("Settings")],
                ["F", qsTr("Full screen")],
                ["Esc", qsTr("Close")],
                ["?", qsTr("Shortcuts")],
                ["Q", qsTr("Quit")]
            ]
            delegate: RowLayout {
                required property var modelData
                Layout.columnSpan: 2
                spacing: 28
                Text {
                    Layout.preferredWidth: 72
                    horizontalAlignment: Text.AlignRight
                    text: modelData[0]
                    color: theme.accent
                    font.pixelSize: 15
                    font.weight: Font.Bold
                }
                Text { text: modelData[1]; color: "#d6d8dd"; font.pixelSize: 15 }
            }
        }
    }
}
