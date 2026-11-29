import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

// Everything here saves as soon as it changes; there's no Save button.
Drawer {
    id: panel
    edge: Qt.RightEdge
    property var resolve
    readonly property var swatches: ["accent", "#f7768e", "#ff9e64", "#e0af68", "#9ece6a", "#7dcfff", "#bb9af7"]

    Material.roundedScale: theme.radius
    background: Rectangle { color: "#141519" }

    component SectionTitle: Label {
        Layout.topMargin: 18
        font.pixelSize: 12
        font.weight: Font.Bold
        font.letterSpacing: 1.5
        color: "#8a8f98"
    }

    // A labelled number field for one length of a routine.
    component Length: ColumnLayout {
        id: length
        property alias label: caption.text
        property int value
        property int to: 600
        property string suffix: qsTr("min")
        signal edited(int value)
        Layout.fillWidth: true
        spacing: 2
        Label { id: caption; color: "#8a8f98"; font.pixelSize: 12 }
        RowLayout {
            Layout.fillWidth: true
            SpinBox {
                Layout.fillWidth: true
                from: 1; to: length.to
                editable: true
                value: length.value
                onValueModified: length.edited(value)
            }
            Label { text: length.suffix; color: "#8a8f98"; Layout.preferredWidth: 52 }
        }
    }

    ScrollView {
        anchors.fill: parent
        contentWidth: availableWidth
        clip: true

        ColumnLayout {
            width: parent.width
            spacing: 6

            Label {
                Layout.margins: 20
                Layout.bottomMargin: 0
                text: qsTr("Settings")
                font.pixelSize: 22
                font.weight: Font.Bold
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.margins: 20
                Layout.topMargin: 0
                spacing: 4

                SectionTitle { text: qsTr("ROUTINES") }

                Repeater {
                    // Counted, not the list itself, so editing a field doesn't
                    // rebuild the cards and steal focus mid-typing.
                    model: pomo.routines.length

                    Rectangle {
                        id: card
                        required property int index
                        readonly property var routine: pomo.routines[index] || {}
                        readonly property bool current: index === pomo.routineIndex
                        Layout.fillWidth: true
                        Layout.topMargin: 6
                        implicitHeight: cardColumn.implicitHeight + 24
                        radius: theme.radius
                        color: "#1b1c21"
                        border.color: current ? Qt.alpha(panel.resolve(routine.color), 0.6) : "#24262c"

                        ColumnLayout {
                            id: cardColumn
                            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
                            spacing: 8

                            RowLayout {
                                Layout.fillWidth: true
                                TextField {
                                    Layout.fillWidth: true
                                    placeholderText: qsTr("Name")
                                    text: card.routine.name || ""
                                    color: panel.resolve(card.routine.color)
                                    font.weight: Font.Bold
                                    onEditingFinished: if (text.trim() !== "") pomo.updateRoutine(card.index, "name", text.trim())
                                }
                                Button {
                                    text: card.current ? qsTr("In use") : qsTr("Use")
                                    enabled: !card.current
                                    flat: true
                                    onClicked: pomo.selectRoutine(card.index)
                                }
                                ToolButton {
                                    text: "✕"
                                    enabled: pomo.routines.length > 1
                                    onClicked: pomo.removeRoutine(card.index)
                                    ToolTip.visible: hovered
                                    ToolTip.text: qsTr("Delete")
                                }
                            }

                            Row {
                                spacing: 8
                                Repeater {
                                    model: panel.swatches
                                    Rectangle {
                                        required property string modelData
                                        width: 22; height: 22; radius: 11
                                        color: panel.resolve(modelData)
                                        border.width: card.routine.color === modelData ? 3 : 0
                                        border.color: "#f2f3f5"
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: pomo.updateRoutine(card.index, "color", parent.modelData)
                                        }
                                    }
                                }
                            }

                            GridLayout {
                                Layout.fillWidth: true
                                columns: 2
                                columnSpacing: 12
                                rowSpacing: 6
                                Length {
                                    label: qsTr("Work")
                                    value: card.routine.work || 1
                                    onEdited: v => pomo.updateRoutine(card.index, "work", v)
                                }
                                Length {
                                    label: qsTr("Sessions before the long break")
                                    value: card.routine.sessions || 1
                                    to: 12
                                    suffix: ""
                                    onEdited: v => pomo.updateRoutine(card.index, "sessions", v)
                                }
                                Length {
                                    label: qsTr("Break")
                                    value: card.routine.shortBreak || 1
                                    onEdited: v => pomo.updateRoutine(card.index, "shortBreak", v)
                                }
                                Length {
                                    label: qsTr("Long break")
                                    value: card.routine.longBreak || 1
                                    onEdited: v => pomo.updateRoutine(card.index, "longBreak", v)
                                }
                            }
                        }
                    }
                }

                Button {
                    Layout.topMargin: 4
                    text: qsTr("+ New routine")
                    flat: true
                    onClicked: pomo.addRoutine()
                }

                SectionTitle { text: qsTr("CYCLE") }
                Switch {
                    Layout.fillWidth: true
                    text: qsTr("Start breaks automatically")
                    checked: pomo.autoStartBreaks
                    onToggled: pomo.autoStartBreaks = checked
                }
                Switch {
                    Layout.fillWidth: true
                    text: qsTr("Start work automatically after a break")
                    checked: pomo.autoStartWork
                    onToggled: pomo.autoStartWork = checked
                }

                SectionTitle { text: qsTr("SOUND") }
                RowLayout {
                    Layout.fillWidth: true
                    Label { text: qsTr("Volume") }
                    Slider {
                        id: volume
                        Layout.fillWidth: true
                        from: 0; to: 1
                        value: pomo.volume
                        onMoved: pomo.volume = value
                        onPressedChanged: if (!pressed) chime.preview("work", value)
                    }
                    Label { text: Math.round(volume.value * 100) + " %"; Layout.preferredWidth: 44 }
                }
                Label {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    color: "#6c7079"
                    font.pixelSize: 12
                    text: qsTr("Your own sounds: put work-end.wav or break-end.wav in ~/.local/share/pomo/sounds and restart.")
                }

                SectionTitle { text: qsTr("LANGUAGE") }
                ComboBox {
                    Layout.fillWidth: true
                    textRole: "label"
                    valueRole: "code"
                    model: [
                        { label: qsTr("Same as Omarchy"), code: "" },
                        { label: "Français", code: "fr" },
                        { label: "English", code: "en" }
                    ]
                    Component.onCompleted: currentIndex = indexOfValue(pomo.language)
                    onActivated: pomo.language = currentValue
                }
            }
        }
    }
}
