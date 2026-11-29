import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts
import QtQuick.Shapes

ApplicationWindow {
    id: win
    width: 680
    height: 720
    minimumWidth: 380
    minimumHeight: 480
    visible: true
    title: pomo.started ? clock(pomo.remainingMs) + " · " + pomo.name + " — Pomo" : "Pomo"
    color: "#0e0e10"

    Material.theme: Material.Dark
    Material.accent: theme.accent
    Material.roundedScale: theme.radius

    property bool helpVisible: false
    readonly property bool typing: settings.opened || quitDialog.opened
    readonly property color tint: resolve(pomo.color)
    readonly property real progress: 1 - pomo.remainingMs / (pomo.duration * 1000)
    readonly property string display: "Inter Display"

    // "accent" in a preset means the Omarchy theme's accent, followed live.
    function resolve(raw) { return raw === "accent" || !raw ? theme.accent : raw }

    function clock(ms) {
        const total = Math.ceil(ms / 1000)
        const h = Math.floor(total / 3600), m = Math.floor(total % 3600 / 60), s = total % 60
        const pad = n => (n < 10 ? "0" : "") + n
        return (h > 0 ? h + ":" + pad(m) : pad(m)) + ":" + pad(s)
    }

    function focusTime(seconds) {
        const h = Math.floor(seconds / 3600), m = Math.round(seconds % 3600 / 60)
        if (h === 0)
            return qsTr("%1 min").arg(m)
        return qsTr("%1 h %2").arg(h).arg((m < 10 ? "0" : "") + m)
    }

    // Space is the main action: it dismisses the end-of-session screen first,
    // and starts the next session when it didn't start on its own.
    function primary() {
        if (flash.shown) {
            flash.dismiss()
            if (!pomo.running)
                pomo.toggle()
            return
        }
        pomo.toggle()
    }

    function quit() {
        if (pomo.started && pomo.kind === "work")
            quitDialog.open()
        else
            Qt.quit()
    }

    Connections {
        target: pomo
        function onSessionFinished(name, kind, nextName, nextKind, nextColor, nextStarted) {
            flash.show(name, kind, nextName, win.resolve(nextColor), nextStarted)
            win.alert(0)
        }
    }

    Shortcut { sequence: "Space"; enabled: !win.typing; context: Qt.ApplicationShortcut; onActivated: win.primary() }
    Shortcut { sequence: "R"; enabled: !win.typing; context: Qt.ApplicationShortcut; onActivated: pomo.reset() }
    Shortcut { sequence: "S"; enabled: !win.typing; context: Qt.ApplicationShortcut; onActivated: { flash.dismiss(); pomo.skip() } }
    Shortcut { sequence: "F"; enabled: !win.typing; context: Qt.ApplicationShortcut; onActivated: win.visibility = win.visibility === Window.FullScreen ? Window.Windowed : Window.FullScreen }
    Shortcut { sequence: "Q"; enabled: !win.typing; context: Qt.ApplicationShortcut; onActivated: win.quit() }
    Shortcut { sequence: "?"; enabled: !win.typing; context: Qt.ApplicationShortcut; onActivated: win.helpVisible = !win.helpVisible }
    Shortcut { sequence: ","; enabled: !win.typing; context: Qt.ApplicationShortcut; onActivated: settings.open() }
    Shortcut {
        sequence: "Esc"; context: Qt.ApplicationShortcut
        onActivated: {
            if (flash.shown) flash.dismiss()
            else if (win.helpVisible) win.helpVisible = false
            else if (settings.opened) settings.close()
            else if (win.visibility === Window.FullScreen) win.visibility = Window.Windowed
        }
    }
    Shortcut { sequence: "1"; enabled: !win.typing; context: Qt.ApplicationShortcut; onActivated: { flash.dismiss(); pomo.select(0) } }
    Shortcut { sequence: "2"; enabled: !win.typing; context: Qt.ApplicationShortcut; onActivated: { flash.dismiss(); pomo.select(1) } }
    Shortcut { sequence: "3"; enabled: !win.typing; context: Qt.ApplicationShortcut; onActivated: { flash.dismiss(); pomo.select(2) } }
    Shortcut { sequence: "4"; enabled: !win.typing; context: Qt.ApplicationShortcut; onActivated: { flash.dismiss(); pomo.select(3) } }
    Shortcut { sequence: "5"; enabled: !win.typing; context: Qt.ApplicationShortcut; onActivated: { flash.dismiss(); pomo.select(4) } }
    Shortcut { sequence: "6"; enabled: !win.typing; context: Qt.ApplicationShortcut; onActivated: { flash.dismiss(); pomo.select(5) } }
    Shortcut { sequence: "7"; enabled: !win.typing; context: Qt.ApplicationShortcut; onActivated: { flash.dismiss(); pomo.select(6) } }
    Shortcut { sequence: "8"; enabled: !win.typing; context: Qt.ApplicationShortcut; onActivated: { flash.dismiss(); pomo.select(7) } }
    Shortcut { sequence: "9"; enabled: !win.typing; context: Qt.ApplicationShortcut; onActivated: { flash.dismiss(); pomo.select(8) } }

    // Right-to-left languages mirror the window; the Translator sets the
    // application's layout direction.
    Item {
        anchors.fill: parent
        LayoutMirroring.enabled: Qt.application.layoutDirection === Qt.RightToLeft
        LayoutMirroring.childrenInherit: true

        // A soft glow in the session's color that breathes while the clock
        // runs, slower and dimmer during breaks.
        Shape {
            id: glow
            anchors.fill: parent
            opacity: pomo.running ? 0.9 : 0.35
            Behavior on opacity { NumberAnimation { duration: 900; easing.type: Easing.InOutQuad } }
            property real breath: 1
            SequentialAnimation on breath {
                running: pomo.running
                loops: Animation.Infinite
                NumberAnimation { to: 1.18; duration: pomo.kind === "work" ? 3200 : 5000; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1; duration: pomo.kind === "work" ? 3200 : 5000; easing.type: Easing.InOutSine }
            }
            ShapePath {
                strokeWidth: -1
                fillGradient: RadialGradient {
                    centerX: glow.width / 2; centerY: ring.mapToItem(glow, 0, ring.height / 2).y
                    focalX: centerX; focalY: centerY
                    centerRadius: Math.max(glow.width, glow.height) * 0.55 * glow.breath
                    focalRadius: 0
                    GradientStop { position: 0; color: Qt.alpha(win.tint, pomo.kind === "work" ? 0.20 : 0.14) }
                    GradientStop { position: 0.6; color: Qt.alpha(win.tint, 0.04) }
                    GradientStop { position: 1; color: "transparent" }
                }
                PathRectangle { width: glow.width; height: glow.height }
            }
        }

        // Today's numbers on the left, settings and help on the right.
        RowLayout {
            id: topBar
            anchors { top: parent.top; left: parent.left; right: parent.right; margins: 18 }
            spacing: 12

            Label {
                Layout.fillWidth: true
                elide: Text.ElideRight
                color: "#8a8f98"
                font.pixelSize: 13
                text: pomo.todaySessions === 0 ? qsTr("No session yet today")
                    : qsTr("%n sessions", "", pomo.todaySessions) + "  ·  " + win.focusTime(pomo.todayFocusSeconds)
                      + (pomo.streak > 1 ? "  ·  " + qsTr("%n-day streak", "", pomo.streak) : "")
            }
            ToolButton {
                text: qsTr("Settings")
                font.pixelSize: 13
                flat: true
                onClicked: settings.open()
            }
            ToolButton {
                text: "?"
                font.pixelSize: 15
                flat: true
                onClicked: win.helpVisible = true
            }
        }

        Label {
            id: problem
            anchors { top: topBar.bottom; horizontalCenter: parent.horizontalCenter }
            visible: text !== ""
            text: pomo.saveError || chime.problem
            color: "#f7768e"
            font.pixelSize: 13
        }

        // The name, the ring, and the dots share whatever height is left
        // between the top bar and the presets.
        Item {
            id: stage
            anchors { top: problem.visible ? problem.bottom : topBar.bottom; bottom: chips.top; left: parent.left; right: parent.right; margins: 12 }
        }

        ColumnLayout {
            anchors.centerIn: stage
            width: stage.width - 24
            spacing: Math.min(stage.height * 0.04, 22)

            // The session's name, as big as the window allows.
            Text {
                id: nameLabel
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(win.width * 0.13, stage.height * 0.15, 96)
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: pomo.name
                color: win.tint
                font.family: win.display
                font.weight: Font.Black
                font.letterSpacing: 2
                font.pixelSize: Math.round(Layout.preferredHeight)
                fontSizeMode: Text.HorizontalFit
                minimumPixelSize: 18
                Behavior on color { ColorAnimation { duration: 500 } }
            }

            Item {
                id: ring
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: Math.max(120, Math.min(win.width * 0.74, stage.height - nameLabel.height - 60))
                Layout.preferredHeight: Layout.preferredWidth

                TimerRing {
                    anchors.fill: parent
                    progress: win.progress
                    color: win.tint
                    running: pomo.running
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: win.primary()
                }

                Column {
                    anchors.centerIn: parent
                    spacing: 4

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: win.clock(pomo.remainingMs)
                        color: "#f2f3f5"
                        font.family: win.display
                        font.weight: Font.DemiBold
                        font.pixelSize: Math.round(ring.width * (pomo.remainingMs >= 3600000 ? 0.19 : 0.25))
                        font.features: { "tnum": 1 }
                        opacity: pomo.started && !pomo.running ? 0.55 : 1
                        Behavior on opacity { NumberAnimation { duration: 250 } }
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: pomo.running ? "" : pomo.started ? qsTr("Paused") : qsTr("Space to start")
                        color: "#8a8f98"
                        font.pixelSize: Math.max(12, Math.round(ring.width * 0.045))
                        font.letterSpacing: 1
                    }
                }
            }

            // One dot per work session before the long break.
            Row {
                Layout.alignment: Qt.AlignHCenter
                spacing: 10
                visible: pomo.longBreakEvery > 0
                Repeater {
                    model: pomo.longBreakEvery
                    Rectangle {
                        required property int index
                        width: 10; height: 10; radius: 5
                        color: index < pomo.cycleDone ? win.tint : "transparent"
                        border.color: index < pomo.cycleDone ? win.tint : "#3a3d44"
                        border.width: 1.5
                        Behavior on color { ColorAnimation { duration: 400 } }
                    }
                }
            }
        }

        // The presets, numbered like their shortcuts.
        Flow {
            id: chips
            anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter; bottomMargin: 20 }
            // A Flow takes its width from outside, so measure the chips to
            // keep a single centred line when they fit.
            readonly property real total: {
                let w = -spacing
                for (const child of children)
                    if (child.width > 0)
                        w += child.width + spacing
                return w
            }
            width: Math.min(total, parent.width - 32)
            spacing: 6
            Repeater {
                model: pomo.presets.length
                Rectangle {
                    id: chip
                    required property int index
                    readonly property var preset: pomo.presets[index]
                    readonly property bool current: index === pomo.currentIndex
                    readonly property color chipColor: win.resolve(preset.color)
                    width: chipLabel.implicitWidth + 20
                    height: 32
                    radius: Math.min(theme.radius, 16)
                    color: current ? Qt.alpha(chipColor, 0.18) : chipMouse.containsMouse ? "#1c1d22" : "transparent"
                    border.color: current ? Qt.alpha(chipColor, 0.6) : "#26282e"
                    Text {
                        id: chipLabel
                        anchors.centerIn: parent
                        textFormat: Text.StyledText
                        text: (chip.index < 9 ? "<font color='#5c6068'>" + (chip.index + 1) + "</font>  " : "")
                              + chip.preset.name + "  <font color='#5c6068'>" + chip.preset.minutes + "′</font>"
                        color: chip.current ? chip.chipColor : "#b6bac2"
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                    }
                    MouseArea {
                        id: chipMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { flash.dismiss(); pomo.select(chip.index) }
                    }
                }
            }
        }

        EndFlash {
            id: flash
            anchors.fill: parent
            display: win.display
            onStartRequested: win.primary()
        }

        HelpOverlay {
            anchors.fill: parent
            visible: win.helpVisible
            onClosed: win.helpVisible = false
        }
    }

    SettingsPanel {
        id: settings
        width: Math.min(win.width * 0.92, 460)
        height: win.height
        resolve: win.resolve
    }

    Dialog {
        id: quitDialog
        anchors.centerIn: parent
        width: Math.min(420, win.width - 40)
        modal: true
        title: qsTr("Quit during a session?")
        Label { width: parent.width; wrapMode: Text.Wrap; text: qsTr("The time spent on %1 won't be saved.").arg(pomo.name) }
        standardButtons: Dialog.Cancel | Dialog.Yes
        onAccepted: Qt.quit()
    }
}
