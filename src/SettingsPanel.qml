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

    function breaks() {
        return pomo.presets.filter(p => p.kind === "break")
    }

    component SectionTitle: Label {
        Layout.topMargin: 18
        font.pixelSize: 12
        font.weight: Font.Bold
        font.letterSpacing: 1.5
        color: "#8a8f98"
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
                RowLayout {
                    Layout.fillWidth: true
                    Label { Layout.fillWidth: true; text: qsTr("Long break every"); wrapMode: Text.Wrap }
                    SpinBox {
                        from: 0; to: 12
                        value: pomo.longBreakEvery
                        textFromValue: v => v === 0 ? qsTr("never") : qsTr("%n sessions", "", v)
                        onValueModified: pomo.longBreakEvery = value
                        Layout.preferredWidth: 190
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    visible: pomo.longBreakEvery > 0
                    Label { Layout.fillWidth: true; text: qsTr("Long break") }
                    ComboBox {
                        Layout.preferredWidth: 190
                        model: panel.breaks()
                        textRole: "name"
                        valueRole: "id"
                        // Re-read once the model fills in, or it stays blank.
                        currentIndex: count, indexOfValue(pomo.longBreak)
                        onActivated: pomo.longBreak = currentValue
                    }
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

                SectionTitle { text: qsTr("PRESETS") }

                Repeater {
                    // Counted, not the list itself, so editing a field doesn't
                    // rebuild the rows and steal focus mid-typing.
                    model: pomo.presets.length

                    Rectangle {
                        id: row
                        required property int index
                        readonly property var preset: pomo.presets[index] || {}
                        readonly property bool work: preset.kind === "work"
                        Layout.fillWidth: true
                        Layout.topMargin: 6
                        implicitHeight: rowColumn.implicitHeight + 24
                        radius: theme.radius
                        color: "#1b1c21"
                        border.color: row.index === pomo.currentIndex ? Qt.alpha(panel.resolve(preset.color), 0.5) : "#24262c"

                        ColumnLayout {
                            id: rowColumn
                            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
                            spacing: 6

                            RowLayout {
                                Layout.fillWidth: true
                                TextField {
                                    Layout.fillWidth: true
                                    placeholderText: qsTr("Name")
                                    text: row.preset.name || ""
                                    color: panel.resolve(row.preset.color)
                                    font.weight: Font.Bold
                                    onEditingFinished: if (text.trim() !== "") pomo.updatePreset(row.index, "name", text.trim())
                                }
                                SpinBox {
                                    from: 1; to: 600
                                    editable: true
                                    value: row.preset.minutes || 1
                                    onValueModified: pomo.updatePreset(row.index, "minutes", value)
                                    Layout.preferredWidth: 140
                                }
                                Label { text: "min"; color: "#8a8f98" }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6
                                ComboBox {
                                    Layout.preferredWidth: 130
                                    model: [qsTr("Work"), qsTr("Break")]
                                    currentIndex: row.work ? 0 : 1
                                    onActivated: pomo.updatePreset(row.index, "kind", currentIndex === 0 ? "work" : "break")
                                }
                                Repeater {
                                    model: panel.swatches
                                    Rectangle {
                                        required property string modelData
                                        width: 22; height: 22; radius: 11
                                        color: panel.resolve(modelData)
                                        border.width: row.preset.color === modelData ? 3 : 0
                                        border.color: "#f2f3f5"
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: pomo.updatePreset(row.index, "color", parent.modelData)
                                        }
                                    }
                                }
                                Item { Layout.fillWidth: true }
                                ToolButton {
                                    text: "✕"
                                    enabled: pomo.presets.length > 1
                                    onClicked: pomo.removePreset(row.index)
                                    ToolTip.visible: hovered
                                    ToolTip.text: qsTr("Delete")
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                visible: row.work
                                Label { Layout.fillWidth: true; text: qsTr("Then"); color: "#8a8f98" }
                                ComboBox {
                                    Layout.preferredWidth: 190
                                    model: panel.breaks()
                                    textRole: "name"
                                    valueRole: "id"
                                    currentIndex: count, indexOfValue(row.preset.pause)
                                    onActivated: pomo.updatePreset(row.index, "pause", currentValue)
                                }
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.topMargin: 8
                    Button { text: qsTr("+ Work"); flat: true; onClicked: pomo.addPreset("work") }
                    Button { text: qsTr("+ Break"); flat: true; onClicked: pomo.addPreset("break") }
                }
            }
        }
    }
}
