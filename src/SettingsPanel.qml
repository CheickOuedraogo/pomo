import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Dialogs
import QtQuick.Layouts

// Everything here saves as soon as it changes; there's no Save button.
Drawer {
    id: panel
    edge: Qt.RightEdge
    property var resolve
    readonly property var swatches: ["accent", "#f7768e", "#ff9e64", "#e0af68", "#9ece6a", "#7dcfff", "#bb9af7"]

    // The routine whose fields are unfolded, or -1.
    property int expanded: -1

    Material.roundedScale: theme.radius
    background: Rectangle { color: "#141519" }

    component SectionTitle: Label {
        Layout.topMargin: 28
        Layout.bottomMargin: 4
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

    FolderDialog {
        id: folderDialog
        title: qsTr("Folder of pictures")
        onAccepted: pomo.setImageOption("folder", decodeURIComponent(selectedFolder.toString().replace(/^file:\/\//, "")))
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
                        readonly property bool open: panel.expanded === index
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

                            // The summary; a click unfolds the rest.
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 10
                                Rectangle { implicitWidth: 10; implicitHeight: 10; radius: 5; color: panel.resolve(card.routine.color) }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    TapHandler { onTapped: panel.expanded = card.open ? -1 : card.index }
                                    Label {
                                        Layout.fillWidth: true
                                        text: card.routine.name || ""
                                        elide: Text.ElideRight
                                        font.pixelSize: 14
                                        font.weight: Font.Bold
                                    }
                                    Label {
                                        text: card.routine.work + "′ · " + card.routine.shortBreak + "′ · " + card.routine.longBreak + "′  ×" + card.routine.sessions
                                        color: "#8a8f98"
                                        font.pixelSize: 12
                                    }
                                }
                                Label {
                                    visible: card.current
                                    text: qsTr("In use")
                                    color: panel.resolve(card.routine.color)
                                    font.pixelSize: 13
                                }
                                PillButton {
                                    visible: !card.current
                                    implicitHeight: 32
                                    text: qsTr("Use")
                                    onClicked: pomo.selectRoutine(card.index)
                                }
                                PillButton {
                                    implicitHeight: 32
                                    text: card.open ? qsTr("Close") : qsTr("Edit")
                                    onClicked: panel.expanded = card.open ? -1 : card.index
                                }
                            }

                            TextField {
                                Layout.fillWidth: true
                                Layout.topMargin: 8
                                visible: card.open
                                placeholderText: qsTr("Name")
                                text: card.routine.name || ""
                                onEditingFinished: if (text.trim() !== "") pomo.updateRoutine(card.index, "name", text.trim())
                            }

                            Row {
                                visible: card.open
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
                                visible: card.open
                                // Side by side, the number fields need this much room.
                                columns: panel.width < 440 ? 1 : 2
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
                            PillButton {
                                Layout.alignment: Qt.AlignRight
                                Layout.topMargin: 4
                                visible: card.open && pomo.routines.length > 1
                                implicitHeight: 32
                                text: qsTr("Delete")
                                onClicked: {
                                    panel.expanded = -1
                                    pomo.removeRoutine(card.index)
                                }
                            }
                        }
                    }
                }

                PillButton {
                    Layout.topMargin: 8
                    text: qsTr("+ New routine")
                    onClicked: {
                        pomo.addRoutine()
                        panel.expanded = pomo.routines.length - 1
                    }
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
                    text: qsTr("Start work automatically after a short break")
                    checked: pomo.autoStartWork
                    onToggled: pomo.autoStartWork = checked
                }
                Label {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    color: "#6c7079"
                    font.pixelSize: 12
                    text: pomo.autoStartBreaks && pomo.autoStartWork
                        ? qsTr("The whole cycle runs on its own, then the timer stops.")
                        : qsTr("After the long break, the cycle is over and the timer stops.")
                }

                SectionTitle { text: qsTr("PICTURES") }
                Switch {
                    Layout.fillWidth: true
                    text: qsTr("Image mode")
                    checked: pomo.images.enabled === true
                    onToggled: pomo.setImageOption("enabled", checked)
                }
                Label {
                    Layout.fillWidth: true
                    wrapMode: Text.WrapAnywhere
                    color: "#8a8f98"
                    font.pixelSize: 12
                    text: pomo.images.folder || gallery.folder || qsTr("Default folder: pomo, in your pictures")
                }
                RowLayout {
                    PillButton { text: qsTr("Choose folder…"); onClicked: folderDialog.open() }
                    PillButton {
                        text: qsTr("Open folder")
                        enabled: pomo.images.enabled === true
                        onClicked: Qt.openUrlExternally(gallery.folderUrl)
                    }
                    PillButton {
                        text: qsTr("Default")
                        visible: !!pomo.images.folder
                        onClicked: pomo.setImageOption("folder", "")
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    Label { text: qsTr("Change picture") }
                    ComboBox {
                        Layout.fillWidth: true
                        textRole: "label"
                        valueRole: "seconds"
                        model: [
                            { label: qsTr("Every 30 seconds"), seconds: 30 },
                            { label: qsTr("Every minute"), seconds: 60 },
                            { label: qsTr("Every 5 minutes"), seconds: 300 },
                            { label: qsTr("Every 15 minutes"), seconds: 900 },
                            { label: qsTr("At each session"), seconds: 0 }
                        ]
                        Component.onCompleted: currentIndex = indexOfValue(pomo.images.interval)
                        onActivated: pomo.setImageOption("interval", currentValue)
                    }
                }
                Switch {
                    Layout.fillWidth: true
                    text: qsTr("Shuffle")
                    checked: pomo.images.shuffle === true
                    onToggled: pomo.setImageOption("shuffle", checked)
                }
                Switch {
                    Layout.fillWidth: true
                    text: qsTr("Fill the window (crops the edges)")
                    checked: pomo.images.crop === true
                    onToggled: pomo.setImageOption("crop", checked)
                }
                Switch {
                    Layout.fillWidth: true
                    text: qsTr("Big clock in the middle of the picture")
                    checked: pomo.images.clockOver === true
                    onToggled: pomo.setImageOption("clockOver", checked)
                }
                Switch {
                    Layout.fillWidth: true
                    text: qsTr("Reveal: blurred at first, sharp at the end")
                    checked: pomo.images.reveal === true
                    onToggled: pomo.setImageOption("reveal", checked)
                }
                Label {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    color: "#6c7079"
                    font.pixelSize: 12
                    text: qsTr("Pictures in a pauses subfolder are shown during breaks.")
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
