import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Controls.Material

// Image mode: one picture from the folder fills the whole window, and the
// clock floats on it. Everything but the clock and a thin progress line
// fades away while the timer runs and the pointer rests ("calm").
Item {
    id: stage
    property color tint
    property string title
    property string clock
    property string status
    property string display
    property real progress: 0
    property bool onBreak: false
    property bool running: false
    property bool started: false
    // Set by the window: nothing has moved for a while, hide the chrome.
    property bool calm: false
    // Room the window's own top bar and footer take, while they show.
    property real topInset: 0
    property real bottomInset: 0
    property int gutter: 24
    signal activated()
    signal skipRequested()
    signal stopRequested()
    signal fullScreenRequested()

    // The pointer is on one of the stage's own controls: stay awake.
    readonly property bool busy: barHover.hovered || pinMouse.containsMouse || previousButton.hovered || nextButton.hovered

    readonly property var options: pomo.images
    // Large clock in the middle of the picture, or a quiet one in the corner.
    readonly property bool centred: options.clockOver === true
    readonly property bool fit: options.crop === false
    // "Reveal" starts a work session blurred and sharpens as it goes.
    readonly property real blur: options.reveal && !onBreak ? Math.max(0, 1 - progress) : 0
    // Wide enough for the controls beside the corner clock.
    readonly property bool roomy: width >= 640
    readonly property bool barBeside: !centred && roomy
    property real chrome: calm ? 0 : 1
    Behavior on chrome { NumberAnimation { duration: 600; easing.type: Easing.InOutQuad } }

    Rectangle { anchors.fill: parent; color: "#0b0b0d" }

    // One of the two stacked pictures; the next one loads in the hidden layer
    // and fades in once it is ready.
    component Picture: AnimatedImage {
        property bool front: false
        anchors.fill: parent
        asynchronous: true
        autoTransform: true
        cache: false
        fillMode: stage.fit ? Image.PreserveAspectFit : Image.PreserveAspectCrop
        opacity: front ? 1 : 0
        playing: front
        Behavior on opacity { NumberAnimation { duration: 900; easing.type: Easing.InOutQuad } }
        onStatusChanged: if (status === AnimatedImage.Ready || status === AnimatedImage.Error) frame.swap(this)
    }

    Item {
        id: frame
        anchors.fill: parent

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

        // When the whole picture is shown, a blurred, darkened copy of it
        // fills the bands on its sides instead of flat black.
        Image {
            id: ambient
            anchors.fill: parent
            visible: false
            asynchronous: true
            autoTransform: true
            cache: false
            fillMode: Image.PreserveAspectCrop
            sourceSize: Qt.size(480, 480)
            source: stage.fit && frame.shown ? frame.shown.source : ""
        }
        MultiEffect {
            anchors.fill: parent
            visible: stage.fit && ambient.status === Image.Ready
            source: ambient
            autoPaddingEnabled: false
            blurEnabled: true
            blur: 1
            blurMax: 48
            brightness: -0.18
            saturation: -0.1
        }

        Item {
            id: pictures
            anchors.fill: parent
            layer.enabled: stage.blur > 0
            Picture { id: first; front: true }
            Picture { id: second }
        }
        MultiEffect {
            anchors.fill: parent
            visible: stage.blur > 0
            source: pictures
            autoPaddingEnabled: false
            blurEnabled: true
            blur: stage.blur
            blurMax: 64
        }

        MouseArea {
            id: mouse
            anchors.fill: parent
            cursorShape: stage.calm ? Qt.BlankCursor : Qt.PointingHandCursor
            property real turned: 0
            property real pressX: 0
            property bool swiped: false
            onPressed: mouse => { pressX = mouse.x; swiped = false }
            // Dragging sideways flips through the pictures.
            onPositionChanged: mouse => {
                if (!pressed || swiped || Math.abs(mouse.x - pressX) < 70)
                    return
                swiped = true
                mouse.x > pressX ? gallery.previous() : gallery.next()
            }
            // One click starts or pauses, a double click goes full screen:
            // the single click waits to be sure it is one.
            onClicked: if (!swiped) clickTimer.restart()
            onDoubleClicked: { clickTimer.stop(); stage.fullScreenRequested() }
            onWheel: wheel => {
                turned += wheel.angleDelta.y || wheel.angleDelta.x
                if (Math.abs(turned) < 120)
                    return
                turned > 0 ? gallery.previous() : gallery.next()
                turned = 0
            }
            Timer {
                id: clickTimer
                interval: Qt.styleHints.mouseDoubleClickInterval
                onTriggered: stage.activated()
            }
        }
    }

    // Shade under the text so it reads on any picture: a band at the top for
    // the window's bar, a deeper one at the bottom for the clock and footer.
    Rectangle {
        anchors { top: parent.top; left: parent.left; right: parent.right }
        height: Math.max(90, stage.topInset + 50)
        opacity: stage.chrome
        gradient: Gradient {
            GradientStop { position: 0; color: "#b3000000" }
            GradientStop { position: 1; color: "transparent" }
        }
    }
    Rectangle {
        anchors { bottom: parent.bottom; left: parent.left; right: parent.right }
        height: stage.centred ? Math.max(120, stage.bottomInset + 80) : Math.min(stage.height * 0.6, 420)
        opacity: stage.centred ? stage.chrome : 0.75 + 0.25 * stage.chrome
        gradient: Gradient {
            GradientStop { position: 0; color: "transparent" }
            GradientStop { position: 0.4; color: "#59000000" }
            GradientStop { position: 0.75; color: "#b3000000" }
            GradientStop { position: 1; color: "#e6000000" }
        }
    }
    Rectangle {
        anchors.fill: parent
        visible: stage.centred
        color: "#000000"
        opacity: 0.3
    }

    // Nothing to show yet: say where the pictures go.
    ColumnLayout {
        anchors.centerIn: parent
        width: Math.min(parent.width - 40, 520)
        spacing: 10
        visible: gallery.count === 0
        Label {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: qsTr("Drop pictures into this folder")
            font.pixelSize: 19
            font.weight: Font.Bold
        }
        Label {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WrapAnywhere
            text: gallery.folder
            color: "#8a8f98"
        }
        PillButton {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: 6
            implicitHeight: 40
            filled: true
            tint: stage.tint
            text: qsTr("Open folder")
            onClicked: Qt.openUrlExternally(gallery.folderUrl)
        }
    }

    // The clock and what it counts. In the corner it sits low on the left,
    // above the footer while that shows and down at the edge once calm; in
    // the middle it is as big as the picture allows.
    Item {
        id: heading
        anchors { left: parent.left; right: parent.right; leftMargin: stage.gutter
                  rightMargin: stage.barBeside ? stage.gutter + bar.width + 24 : stage.gutter }
        // Centred, the clock and its buttons share the room between the bar
        // and the footer.
        readonly property real room: stage.height - stage.topInset - stage.bottomInset
        // In the corner it follows the chrome's fade, so it only glides when
        // the footer comes and goes, not when the window is resized.
        y: stage.centred ? stage.topInset + Math.max(0, (room - height - 22 - bar.height) / 2)
                         : stage.height - height - (stage.gutter + 6) - stage.chrome * (stage.bottomInset + 8 - stage.gutter)
        height: block.implicitHeight

        // A soft shadow so the clock reads on bright pictures too.
        layer.enabled: true
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: "#000000"
            shadowOpacity: 0.7
            shadowBlur: 0.7
            shadowVerticalOffset: 1
        }

        Column {
            id: block
            width: parent.width
            spacing: stage.centred ? 4 : 0

            Text {
                width: parent.width
                horizontalAlignment: stage.centred ? Text.AlignHCenter : Text.AlignLeft
                text: stage.title
                elide: Text.ElideRight
                color: stage.tint
                font.family: stage.display
                font.weight: Font.Black
                font.letterSpacing: 1
                font.pixelSize: stage.centred ? Math.max(20, Math.min(stage.width * 0.05, 48))
                                              : Math.max(15, Math.min(stage.width * 0.028, 22))
                Behavior on color { ColorAnimation { duration: 500 } }
            }
            Text {
                width: parent.width
                horizontalAlignment: stage.centred ? Text.AlignHCenter : Text.AlignLeft
                text: stage.clock
                color: "#f5f6f8"
                font.family: stage.display
                font.weight: stage.centred ? Font.DemiBold : Font.Bold
                font.pixelSize: stage.centred ? Math.max(56, Math.min(stage.width * 0.2, heading.room * 0.4, 220))
                                              : Math.max(44, Math.min(stage.width * 0.1, stage.height * 0.14, 110))
                font.features: { "tnum": 1 }
                lineHeight: 0.92
                opacity: stage.started && !stage.running ? 0.6 : 1
                Behavior on opacity { NumberAnimation { duration: 250 } }
            }
            Text {
                width: parent.width
                horizontalAlignment: stage.centred ? Text.AlignHCenter : Text.AlignLeft
                text: stage.status
                elide: Text.ElideRight
                color: "#d6d8dd"
                font.pixelSize: stage.centred ? 15 : 13
                font.weight: Font.Medium
                font.letterSpacing: 0.5
                opacity: 0.5 + 0.5 * stage.chrome
            }
        }
    }

    // Timer controls: under the clock in the middle, low on the right beside
    // the corner clock, or above it when the window is narrow. They go with
    // the rest of the chrome.
    Row {
        id: bar
        x: stage.barBeside ? stage.width - width - stage.gutter : (stage.width - width) / 2
        y: stage.centred ? heading.y + heading.height + 22
         : stage.barBeside ? heading.y + heading.height - height - 6
         : heading.y - height - 18
        spacing: 10
        opacity: stage.chrome
        visible: opacity > 0.01 && gallery.count > 0
        HoverHandler { id: barHover }
        // Dark behind, so they read on any picture.
        component Pill: PillButton {
            implicitHeight: 42
            tint: "#e6141519"
            filled: true
            font.weight: Font.Medium
            font.pixelSize: 14
        }
        Pill {
            text: qsTr("Stop")
            enabled: stage.started
            opacity: enabled ? 1 : 0.45
            ToolTip.visible: hovered
            ToolTip.delay: 400
            ToolTip.text: qsTr("Start this phase over without saving the time")
            onClicked: stage.stopRequested()
        }
        PillButton {
            width: 140
            implicitHeight: 42
            filled: true
            tint: stage.tint
            font.pixelSize: 15
            text: stage.running ? qsTr("Pause") : stage.started ? qsTr("Resume") : qsTr("Start")
            onClicked: stage.activated()
        }
        Pill { text: qsTr("Skip"); onClicked: stage.skipRequested() }
    }

    // Big, soft arrows on the sides to change the picture.
    component Arrow: RoundButton {
        width: 48
        height: 48
        y: (stage.height - height) / 2
        opacity: stage.chrome * (hovered ? 1 : 0.7)
        visible: opacity > 0.01 && gallery.count > 1
        focusPolicy: Qt.NoFocus
        flat: true
        font.pixelSize: 26
        Material.foreground: "#f2f3f5"
        background: Rectangle {
            radius: width / 2
            color: parent.down ? "#cc000000" : parent.hovered ? "#99000000" : "#59000000"
        }
        HoverHandler { cursorShape: Qt.PointingHandCursor }
    }
    Arrow {
        id: previousButton
        x: stage.gutter - 8
        text: "‹"
        onClicked: gallery.previous()
    }
    Arrow {
        id: nextButton
        x: stage.width - width - stage.gutter + 8
        text: "›"
        onClicked: gallery.next()
    }

    // Holds the current picture, with its place in the folder. Faint, and
    // gone when calm unless the picture is held.
    Rectangle {
        id: pin
        anchors { top: parent.top; right: parent.right; topMargin: stage.topInset + 10; rightMargin: stage.gutter }
        visible: gallery.count > 0 && opacity > 0.01
        width: pinRow.implicitWidth + 20
        height: 30
        radius: 15
        color: pinMouse.containsMouse ? "#b3000000" : "#59000000"
        opacity: stage.calm ? (gallery.pinned ? 0.5 : 0) : pinMouse.containsMouse ? 1 : 0.75
        Behavior on opacity { NumberAnimation { duration: 400 } }
        Row {
            id: pinRow
            anchors.centerIn: parent
            spacing: 8
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 9
                height: 9
                radius: 4.5
                color: gallery.pinned ? stage.tint : "transparent"
                border.width: gallery.pinned ? 0 : 1.5
                border.color: "#f2f3f5"
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: gallery.position + " / " + gallery.count
                color: "#e6e7ea"
                font.pixelSize: 12
                font.features: { "tnum": 1 }
            }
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

    // The session's progress along the bottom edge, there even when calm.
    Rectangle {
        anchors { left: parent.left; bottom: parent.bottom }
        height: 3
        width: parent.width * Math.max(0, Math.min(1, stage.progress))
        color: stage.tint
        opacity: stage.started ? 0.9 : 0
        Behavior on opacity { NumberAnimation { duration: 300 } }
    }
}
