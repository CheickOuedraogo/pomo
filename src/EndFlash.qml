import QtQuick

// The end of a session takes over the window in the next session's color, so
// it's impossible to miss even out of the corner of an eye. When the next
// session started on its own, or the cycle is over, it fades after a few
// seconds; otherwise it waits for Space, a click, or Escape.
Rectangle {
    id: flash
    property string display
    property bool shown: false
    // Milliseconds before it fades on its own; 0 waits for the user.
    property int fadeAfter: 0
    property string doneText
    property string nextName
    property string footnote
    signal startRequested()

    readonly property color foreground: {
        const l = 0.2126 * color.r + 0.7152 * color.g + 0.0722 * color.b
        return l > 0.55 ? "#0e0e10" : "#ffffff"
    }

    visible: opacity > 0
    opacity: 0

    function show(done, next, nextColor, note, fade) {
        doneText = done
        nextName = next
        footnote = note
        fadeAfter = fade
        color = nextColor
        shown = true
        hideTimer.stop()
        if (fade > 0)
            hideTimer.start()
        enter.restart()
    }

    function dismiss() {
        if (!shown)
            return
        shown = false
        hideTimer.stop()
        enter.stop()
        leave.restart()
    }

    Timer { id: hideTimer; interval: flash.fadeAfter; onTriggered: flash.dismiss() }

    // Two quick pulses, then the colour holds.
    SequentialAnimation {
        id: enter
        NumberAnimation { target: flash; property: "opacity"; from: 0; to: 1; duration: 140 }
        NumberAnimation { target: flash; property: "opacity"; to: 0.55; duration: 220 }
        NumberAnimation { target: flash; property: "opacity"; to: 1; duration: 220 }
        NumberAnimation { target: flash; property: "opacity"; to: 0.7; duration: 220 }
        NumberAnimation { target: flash; property: "opacity"; to: 1; duration: 260 }
    }
    NumberAnimation { id: leave; target: flash; property: "opacity"; to: 0; duration: 450; easing.type: Easing.InQuad }

    // Rings that ripple out from the centre while the screen pulses.
    Repeater {
        model: 3
        Rectangle {
            id: ripple
            required property int index
            anchors.centerIn: parent
            width: Math.min(flash.width, flash.height) * 0.4
            height: width
            radius: width / 2
            color: "transparent"
            border.color: flash.foreground
            border.width: 2
            opacity: 0
            // Every ring shares one 2.8 s period, offset by its index.
            SequentialAnimation {
                running: flash.shown
                loops: Animation.Infinite
                PauseAnimation { duration: ripple.index * 700 }
                ParallelAnimation {
                    NumberAnimation { target: ripple; property: "scale"; from: 0.4; to: 2.6; duration: 2100; easing.type: Easing.OutCubic }
                    NumberAnimation { target: ripple; property: "opacity"; from: 0.35; to: 0; duration: 2100 }
                }
                PauseAnimation { duration: (2 - ripple.index) * 700 + 700 }
            }
        }
    }

    Column {
        anchors.centerIn: parent
        width: parent.width - 48
        spacing: 14

        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: flash.doneText.toUpperCase()
            color: flash.foreground
            opacity: 0.75
            font.family: flash.display
            font.weight: Font.Bold
            font.letterSpacing: 3
            font.pixelSize: Math.max(14, Math.round(flash.width * 0.032))
            elide: Text.ElideRight
        }
        Text {
            id: big
            width: parent.width
            height: Math.min(flash.width * 0.17, flash.height * 0.2)
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: flash.nextName
            color: flash.foreground
            font.family: flash.display
            font.weight: Font.Black
            font.pixelSize: Math.round(height)
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: 20
            scale: flash.shown ? 1 : 1.25
            Behavior on scale { NumberAnimation { duration: 700; easing.type: Easing.OutBack } }
        }
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: flash.footnote
            color: flash.foreground
            opacity: 0.75
            font.pixelSize: Math.max(13, Math.round(flash.width * 0.026))
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: flash.shown
        onClicked: flash.fadeAfter > 0 ? flash.dismiss() : flash.startRequested()
    }
}
