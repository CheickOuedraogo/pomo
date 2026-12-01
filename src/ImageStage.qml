import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts

// Image mode: the clock above (or over) one big picture from the folder.
Item {
    id: stage
    property color tint
    property string title
    property string clock
    property string status
    property string display
    property real progress: 0
    property bool onBreak: false
    signal activated()

    readonly property var options: pomo.images
    readonly property bool over: options.clockOver === true
    // "Reveal" starts a work session blurred and sharpens as it goes.
    readonly property real blur: options.reveal && !onBreak ? Math.max(0, 1 - progress) : 0

    component Heading: RowLayout {
        spacing: 12
        Column {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignBottom
            Text {
                width: parent.width
                text: stage.title
                elide: Text.ElideRight
                color: stage.tint
                font.family: stage.display
                font.weight: Font.Black
                font.pixelSize: Math.max(18, Math.min(stage.width * 0.055, 34))
            }
            Text {
                width: parent.width
                text: stage.status
                elide: Text.ElideRight
                color: "#b4b8c0"
                font.pixelSize: 13
            }
        }
        Text {
            Layout.alignment: Qt.AlignBottom
            text: stage.clock
            color: "#f2f3f5"
            font.family: stage.display
            font.weight: Font.DemiBold
            font.pixelSize: Math.max(36, Math.min(stage.width * 0.13, 84))
            font.features: { "tnum": 1 }
        }
    }

    // One of the two stacked pictures; the next one loads in the hidden layer
    // and fades in once it is ready.
    component Picture: AnimatedImage {
        property bool front: false
        anchors.fill: parent
        asynchronous: true
        autoTransform: true
        cache: false
        fillMode: stage.options.crop === false ? Image.PreserveAspectFit : Image.PreserveAspectCrop
        opacity: front ? 1 : 0
        playing: front
        Behavior on opacity { NumberAnimation { duration: 700; easing.type: Easing.InOutQuad } }
        onStatusChanged: if (status === AnimatedImage.Ready || status === AnimatedImage.Error) frame.swap(this)
    }

    Heading {
        id: above
        visible: !stage.over
        anchors { top: parent.top; left: parent.left; right: parent.right }
    }

    Item {
        id: frame
        anchors {
            top: stage.over ? parent.top : above.bottom
            topMargin: stage.over ? 0 : 10
            left: parent.left; right: parent.right; bottom: parent.bottom
        }

        property Picture shown: first
        // URLs are compared as text: two url values are never == in QML.
        function holds(picture) { return String(picture.source) === String(gallery.current) }
        function load() {
            const hidden = shown === first ? second : first
            if (holds(shown))
                hidden.source = ""
            else if (holds(hidden))
                swap(hidden)
            else
                hidden.source = gallery.current
        }
        function swap(picture) {
            if (picture === shown || !holds(picture))
                return
            shown.front = false
            picture.front = true
            shown = picture
        }
        Component.onCompleted: load()
        Connections { target: gallery; function onCurrentChanged() { frame.load() } }

        Item {
            id: pictures
            anchors.fill: parent
            layer.enabled: true
            visible: false
            Rectangle { anchors.fill: parent; color: "#17181c" }
            Picture { id: first; front: true }
            Picture { id: second }
        }
        Rectangle {
            id: corners
            anchors.fill: parent
            radius: Math.max(6, Math.min(theme.radius * 2, 24))
            layer.enabled: true
            visible: false
        }
        MultiEffect {
            anchors.fill: parent
            source: pictures
            maskEnabled: true
            maskSource: corners
            autoPaddingEnabled: false
            blurEnabled: stage.blur > 0
            blur: stage.blur
            blurMax: 64
        }

        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            property real turned: 0
            onClicked: stage.activated()
            onWheel: wheel => {
                turned += wheel.angleDelta.y || wheel.angleDelta.x
                if (Math.abs(turned) < 120)
                    return
                turned > 0 ? gallery.previous() : gallery.next()
                turned = 0
            }
        }

        // Nothing to show yet: say where the pictures go.
        ColumnLayout {
            anchors.centerIn: parent
            width: parent.width - 40
            spacing: 8
            visible: gallery.count === 0
            Label {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                text: qsTr("Drop pictures into this folder")
                font.pixelSize: 17
                font.weight: Font.Bold
            }
            Label {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WrapAnywhere
                text: gallery.folder
                color: "#8a8f98"
            }
            Button {
                Layout.alignment: Qt.AlignHCenter
                text: qsTr("Open folder")
                onClicked: Qt.openUrlExternally(gallery.folderUrl)
            }
        }

        Rectangle {
            visible: stage.over
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: below.implicitHeight + 70
            bottomLeftRadius: corners.radius
            bottomRightRadius: corners.radius
            gradient: Gradient {
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: 1; color: "#e6000000" }
            }
            Heading {
                id: below
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 18 }
            }
        }

        component Control: RoundButton {
            opacity: mouse.containsMouse || hovered ? 0.9 : 0
            visible: opacity > 0 && gallery.count > 1
            focusPolicy: Qt.NoFocus
            Behavior on opacity { NumberAnimation { duration: 200 } }
        }
        Control {
            anchors { left: parent.left; verticalCenter: parent.verticalCenter; margins: 8 }
            text: "‹"
            font.pixelSize: 22
            onClicked: gallery.previous()
        }
        Control {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter; margins: 8 }
            text: "›"
            font.pixelSize: 22
            onClicked: gallery.next()
        }

        // A small dot to hold the current picture, faint until hovered.
        Rectangle {
            id: pin
            anchors { top: parent.top; right: counterChip.left; margins: 10; rightMargin: 6 }
            visible: gallery.count > 0
            width: 26
            height: 26
            radius: 13
            color: "#b3000000"
            opacity: gallery.pinned || mouse.containsMouse || pinMouse.containsMouse ? 0.95 : 0.3
            Behavior on opacity { NumberAnimation { duration: 200 } }
            Rectangle {
                anchors.centerIn: parent
                width: 10
                height: 10
                radius: 5
                color: gallery.pinned ? stage.tint : "transparent"
                border.width: 2
                border.color: gallery.pinned ? stage.tint : "#f2f3f5"
            }
            MouseArea {
                id: pinMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: gallery.togglePin()
            }
            ToolTip.visible: pinMouse.containsMouse
            ToolTip.delay: 400
            ToolTip.text: gallery.pinned ? qsTr("Release the picture") : qsTr("Keep this picture")
        }

        // Which picture this is, and whether it is held.
        Rectangle {
            id: counterChip
            anchors { top: parent.top; right: parent.right; margins: 10 }
            visible: gallery.count > 0 && (mouse.containsMouse || pinMouse.containsMouse || gallery.pinned)
            width: counter.implicitWidth + 20
            height: 26
            radius: 13
            color: "#b3000000"
            Text {
                id: counter
                anchors.centerIn: parent
                text: (gallery.pinned ? qsTr("Pinned") + " · " : "") + gallery.position + " / " + gallery.count
                color: "#f2f3f5"
                font.pixelSize: 12
            }
        }
    }
}
