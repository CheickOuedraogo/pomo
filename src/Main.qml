import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts
import QtQuick.Shapes

ApplicationWindow {
    id: win
    width: 680
    height: 720
    minimumWidth: 400
    minimumHeight: 500
    visible: true
    title: pomo.started ? clock(pomo.remainingMs) + " · " + phaseLabel(pomo.phase) + " — Pomo" : "Pomo"
    color: "#0e0e10"

    Material.theme: Material.Dark
    Material.accent: theme.accent
    Material.roundedScale: theme.radius

    property bool helpVisible: false
    readonly property bool typing: settings.opened || history.opened || quitDialog.opened || routineMenu.opened
    readonly property color tint: phaseColor(pomo.phase)
    readonly property real progress: 1 - pomo.remainingMs / (pomo.duration * 1000)
    readonly property string display: "Inter Display"
    readonly property var routine: pomo.routines[pomo.routineIndex] || {}
    readonly property bool imageMode: pomo.images.enabled === true

    // "accent" in a routine means the Omarchy theme's accent, followed live.
    function resolve(raw) { return raw === "accent" || !raw ? theme.accent : raw }

    // Work wears the routine's colour; breaks are always green, the long
    // break blue, so the phase reads at a glance.
    function phaseColor(phase) {
        return phase === "work" ? resolve(pomo.color) : phase === "short" ? "#9ece6a" : "#7dcfff"
    }

    function phaseLabel(phase) {
        return phase === "work" ? pomo.routineName : phase === "short" ? qsTr("BREAK") : qsTr("LONG BREAK")
    }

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

    // What comes after the current phase, for the line under the cycle.
    function nextPhase() {
        if (pomo.phase === "work")
            return pomo.session >= pomo.sessions ? "long" : "short"
        return "work"
    }

    function minutesOf(phase) {
        return phase === "work" ? routine.work : phase === "short" ? routine.shortBreak : routine.longBreak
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

    function toggleImageMode() { pomo.setImageOption("enabled", !imageMode) }

    function sessionLabel() {
        return pomo.phase === "work" ? qsTr("SESSION %1 / %2").arg(pomo.session).arg(pomo.sessions)
             : pomo.phase === "short" ? qsTr("AFTER SESSION %1 / %2").arg(pomo.session).arg(pomo.sessions)
             : qsTr("CYCLE COMPLETE")
    }

    function pickRoutine(index) {
        flash.dismiss()
        pomo.selectRoutine(index)
    }

    function quit() {
        if (pomo.started && pomo.phase === "work")
            quitDialog.open()
        else
            Qt.quit()
    }

    Connections {
        target: pomo
        function onSessionFinished(phase, routineName, nextPhase, nextColor, nextStarted) {
            const done = phase === "work" ? qsTr("%1 done").arg(routineName)
                       : phase === "short" ? qsTr("Break is over") : qsTr("Long break is over")
            flash.show(done, win.phaseLabel(nextPhase), win.phaseColor(nextPhase), nextStarted)
            win.alert(0)
        }
    }

    Shortcut { sequence: "Space"; enabled: !win.typing; context: Qt.ApplicationShortcut; onActivated: win.primary() }
    Shortcut { sequence: "R"; enabled: !win.typing; context: Qt.ApplicationShortcut; onActivated: pomo.reset() }
    Shortcut { sequence: "S"; enabled: !win.typing; context: Qt.ApplicationShortcut; onActivated: { flash.dismiss(); pomo.skip() } }
    Shortcut { sequence: "I"; enabled: !win.typing; context: Qt.ApplicationShortcut; onActivated: win.toggleImageMode() }
    Shortcut { sequence: "Left"; enabled: win.imageMode && !win.typing; context: Qt.ApplicationShortcut; onActivated: gallery.previous() }
    Shortcut { sequence: "Right"; enabled: win.imageMode && !win.typing; context: Qt.ApplicationShortcut; onActivated: gallery.next() }
    Shortcut { sequence: "P"; enabled: win.imageMode && !win.typing; context: Qt.ApplicationShortcut; onActivated: gallery.togglePin() }
    Shortcut { sequence: "H"; enabled: !win.typing; context: Qt.ApplicationShortcut; onActivated: history.open() }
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
            else if (history.opened) history.close()
            else if (win.visibility === Window.FullScreen) win.visibility = Window.Windowed
        }
    }
    Shortcut { sequence: "1"; enabled: !win.typing; context: Qt.ApplicationShortcut; onActivated: win.pickRoutine(0) }
    Shortcut { sequence: "2"; enabled: !win.typing; context: Qt.ApplicationShortcut; onActivated: win.pickRoutine(1) }
    Shortcut { sequence: "3"; enabled: !win.typing; context: Qt.ApplicationShortcut; onActivated: win.pickRoutine(2) }
    Shortcut { sequence: "4"; enabled: !win.typing; context: Qt.ApplicationShortcut; onActivated: win.pickRoutine(3) }
    Shortcut { sequence: "5"; enabled: !win.typing; context: Qt.ApplicationShortcut; onActivated: win.pickRoutine(4) }
    Shortcut { sequence: "6"; enabled: !win.typing; context: Qt.ApplicationShortcut; onActivated: win.pickRoutine(5) }
    Shortcut { sequence: "7"; enabled: !win.typing; context: Qt.ApplicationShortcut; onActivated: win.pickRoutine(6) }
    Shortcut { sequence: "8"; enabled: !win.typing; context: Qt.ApplicationShortcut; onActivated: win.pickRoutine(7) }
    Shortcut { sequence: "9"; enabled: !win.typing; context: Qt.ApplicationShortcut; onActivated: win.pickRoutine(8) }

    // Right-to-left languages mirror the window; the Translator sets the
    // application's layout direction.
    Item {
        anchors.fill: parent
        LayoutMirroring.enabled: Qt.application.layoutDirection === Qt.RightToLeft
        LayoutMirroring.childrenInherit: true

        // A soft glow in the phase's color that breathes while the clock
        // runs, slower during breaks.
        Shape {
            id: glow
            anchors.fill: parent
            opacity: pomo.running ? 0.9 : 0.35
            Behavior on opacity { NumberAnimation { duration: 900; easing.type: Easing.InOutQuad } }
            property real breath: 1
            SequentialAnimation on breath {
                running: pomo.running
                loops: Animation.Infinite
                NumberAnimation { to: 1.18; duration: pomo.phase === "work" ? 3200 : 5000; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1; duration: pomo.phase === "work" ? 3200 : 5000; easing.type: Easing.InOutSine }
            }
            ShapePath {
                strokeWidth: -1
                fillGradient: RadialGradient {
                    centerX: glow.width / 2; centerY: ring.mapToItem(glow, 0, ring.height / 2).y
                    focalX: centerX; focalY: centerY
                    centerRadius: Math.max(glow.width, glow.height) * 0.55 * glow.breath
                    focalRadius: 0
                    GradientStop { position: 0; color: Qt.alpha(win.tint, pomo.phase === "work" ? 0.20 : 0.14) }
                    GradientStop { position: 0.6; color: Qt.alpha(win.tint, 0.04) }
                    GradientStop { position: 1; color: "transparent" }
                }
                PathRectangle { width: glow.width; height: glow.height }
            }
        }

        // Today's numbers on the left, history, settings and help on the right.
        RowLayout {
            id: topBar
            anchors { top: parent.top; left: parent.left; right: parent.right; margins: 14; leftMargin: 18 }
            spacing: 4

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
                visible: pomo.started
                text: qsTr("Stop")
                font.pixelSize: 13
                focusPolicy: Qt.NoFocus
                onClicked: { flash.dismiss(); pomo.reset() }
            }
            ToolButton {
                text: qsTr("Skip")
                font.pixelSize: 13
                focusPolicy: Qt.NoFocus
                ToolTip.visible: hovered
                ToolTip.delay: 400
                ToolTip.text: qsTr("Next: %1 · %2").arg(win.phaseLabel(win.nextPhase())).arg(qsTr("%1 min").arg(win.minutesOf(win.nextPhase())))
                onClicked: { flash.dismiss(); pomo.skip() }
            }
            ToolButton {
                text: win.imageMode ? qsTr("Timer") : qsTr("Pictures")
                font.pixelSize: 13
                focusPolicy: Qt.NoFocus
                onClicked: win.toggleImageMode()
            }
            ToolButton { text: qsTr("History"); font.pixelSize: 13; onClicked: history.open() }
            ToolButton { text: qsTr("Settings"); font.pixelSize: 13; onClicked: settings.open() }
            ToolButton { text: "?"; font.pixelSize: 15; onClicked: win.helpVisible = true }
        }

        Label {
            id: problem
            anchors { top: topBar.bottom; horizontalCenter: parent.horizontalCenter }
            visible: text !== ""
            text: pomo.saveError || chime.problem
            color: "#f7768e"
            font.pixelSize: 13
        }

        // The name and the ring share whatever height is left between the
        // top bar and the cycle.
        Item {
            id: stage
            anchors { top: problem.visible ? problem.bottom : topBar.bottom; bottom: footer.top; left: parent.left; right: parent.right; margins: 12 }
        }

        Loader {
            anchors { fill: stage; leftMargin: 8; rightMargin: 8 }
            active: win.imageMode
            sourceComponent: ImageStage {
                tint: win.tint
                title: win.phaseLabel(pomo.phase)
                clock: win.clock(pomo.remainingMs)
                status: win.sessionLabel() + (pomo.running ? "" : "  ·  " + (pomo.started ? qsTr("Paused") : qsTr("Space to start")))
                display: win.display
                progress: win.progress
                onBreak: pomo.phase !== "work"
                running: pomo.running
                started: pomo.started
                onActivated: win.primary()
                onSkipRequested: { flash.dismiss(); pomo.skip() }
                onStopRequested: { flash.dismiss(); pomo.reset() }
            }
        }

        ColumnLayout {
            visible: !win.imageMode
            anchors.centerIn: stage
            width: stage.width - 24
            spacing: Math.min(stage.height * 0.04, 22)

            // The phase's name, as big as the window allows.
            Text {
                id: nameLabel
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(win.width * 0.13, stage.height * 0.15, 96)
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: win.phaseLabel(pomo.phase)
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
                Layout.preferredWidth: Math.max(120, Math.min(win.width * 0.74, stage.height - nameLabel.height - 40))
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
                        text: win.sessionLabel()
                        color: Qt.alpha(win.tint, 0.85)
                        font.pixelSize: Math.max(11, Math.round(ring.width * 0.04))
                        font.weight: Font.Bold
                        font.letterSpacing: 2
                    }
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
                        text: pomo.running ? " " : pomo.started ? qsTr("Paused") : qsTr("Space to start")
                        color: "#8a8f98"
                        font.pixelSize: Math.max(12, Math.round(ring.width * 0.045))
                        font.letterSpacing: 1
                    }
                }
            }
        }

        // The routine on the left, what's next on the right, and the whole
        // cycle underneath.
        ColumnLayout {
            id: footer
            anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter; bottomMargin: 22 }
            width: Math.min(parent.width - 40, 620)
            spacing: 10

            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                Rectangle {
                    id: routineChip
                    implicitWidth: chipRow.implicitWidth + 24
                    implicitHeight: 34
                    radius: Math.min(theme.radius, 17)
                    color: chipMouse.containsMouse || routineMenu.opened ? "#1c1d22" : "transparent"
                    border.color: "#2a2c33"

                    Row {
                        id: chipRow
                        anchors.centerIn: parent
                        spacing: 8
                        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 8; height: 8; radius: 4; color: win.resolve(pomo.color) }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: pomo.routineName
                            color: "#e6e7ea"
                            font.pixelSize: 13
                            font.weight: Font.Bold
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: win.routine.work + "′ · " + win.routine.shortBreak + "′ · " + win.routine.longBreak + "′  ×" + pomo.sessions
                            color: "#6c7079"
                            font.pixelSize: 12
                        }
                        Text { anchors.verticalCenter: parent.verticalCenter; text: "▾"; color: "#6c7079"; font.pixelSize: 11 }
                    }
                    MouseArea {
                        id: chipMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: routineMenu.popup(routineChip, 0, -routineMenu.implicitHeight - 6)
                    }
                }

                Item { Layout.fillWidth: true }

                Label {
                    readonly property string next: win.nextPhase()
                    text: qsTr("Next: %1 · %2").arg(win.phaseLabel(next)).arg(qsTr("%1 min").arg(win.minutesOf(next)))
                    color: "#8a8f98"
                    font.pixelSize: 12
                    elide: Text.ElideLeft
                    Layout.maximumWidth: footer.width - routineChip.width - 20
                }
            }

            CycleBar {
                Layout.fillWidth: true
                Layout.preferredHeight: 10
                sessions: pomo.sessions
                session: pomo.session
                phase: pomo.phase
                progress: win.progress
                work: win.routine.work || 1
                shortBreak: win.routine.shortBreak || 1
                longBreak: win.routine.longBreak || 1
                colorFor: phase => win.phaseColor(phase)
            }
        }

        Menu {
            id: routineMenu
            Repeater {
                model: pomo.routines
                MenuItem {
                    required property var modelData
                    required property int index
                    text: (index < 9 ? (index + 1) + "   " : "") + modelData.name + "   "
                          + modelData.work + "′ · " + modelData.shortBreak + "′ · " + modelData.longBreak + "′  ×" + modelData.sessions
                    checkable: true
                    checked: index === pomo.routineIndex
                    onTriggered: win.pickRoutine(index)
                }
            }
            MenuSeparator {}
            MenuItem { text: qsTr("Edit routines…"); onTriggered: settings.open() }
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
        width: Math.min(win.width * 0.92, 480)
        height: win.height
        resolve: win.resolve
    }

    HistoryPanel {
        id: history
        width: Math.min(win.width * 0.92, 480)
        height: win.height
        resolve: win.resolve
        formatDuration: win.focusTime
    }

    Dialog {
        id: quitDialog
        anchors.centerIn: parent
        width: Math.min(420, win.width - 40)
        modal: true
        title: qsTr("Quit during a session?")
        Label { width: parent.width; wrapMode: Text.Wrap; text: qsTr("The time spent on %1 won't be saved.").arg(pomo.routineName) }
        standardButtons: Dialog.Cancel | Dialog.Yes
        onAccepted: Qt.quit()
    }
}
