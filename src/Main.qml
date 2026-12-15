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
    // Every edge of the window keeps the same distance.
    readonly property int gutter: width < 520 ? 16 : 24
    // What the last skip or routine switch saved, shown for a moment.
    property int keptSeconds: 0
    readonly property bool imageMode: pomo.images.enabled === true
    // In image mode, while the clock runs and the pointer rests, everything
    // but the clock fades out and the cursor hides.
    readonly property bool calm: imageMode && pomo.running && !awake.running && !win.typing
                                 && !flash.shown && !win.helpVisible && !(imageStage.item && imageStage.item.busy)
    property real chrome: calm ? 0 : 1
    Behavior on chrome { NumberAnimation { duration: 600; easing.type: Easing.InOutQuad } }
    function wake() { awake.restart() }
    Timer { id: awake; interval: 2800; running: true }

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
            if (flash.fadeAfter === 0 && !pomo.running)
                pomo.toggle()
            return
        }
        pomo.toggle()
    }

    function toggleImageMode() { pomo.setImageOption("enabled", !imageMode); wake() }
    function toggleFullScreen() { visibility = visibility === Window.FullScreen ? Window.Windowed : Window.FullScreen }

    function sessionLabel() {
        return pomo.phase === "work" ? qsTr("SESSION %1 / %2").arg(pomo.session).arg(pomo.sessions)
             : qsTr("AFTER SESSION %1 / %2").arg(pomo.session).arg(pomo.sessions)
    }

    // Time first, so a narrow window cuts the least important part.
    function todayLabel() {
        if (pomo.todayFocusSeconds === 0)
            return qsTr("No session yet today")
        return [focusTime(pomo.todayFocusSeconds),
                pomo.todaySessions > 0 ? qsTr("%n sessions", "", pomo.todaySessions) : "",
                pomo.streak > 1 ? qsTr("%n-day streak", "", pomo.streak) : ""].filter(t => t).join("  ·  ")
    }

    function skip() { flash.dismiss(); pomo.skip() }
    function stop() { flash.dismiss(); pomo.reset() }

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
            flash.show(done, win.phaseLabel(nextPhase), win.phaseColor(nextPhase),
                       nextStarted ? qsTr("Started") : qsTr("Space to start"), nextStarted ? 4500 : 0)
            win.alert(0)
        }
        // Replaces the message above: what the cycle added up to, then home.
        function onCycleFinished(sessions, seconds) {
            flash.show(qsTr("Long break is over"), qsTr("CYCLE COMPLETE"), win.phaseColor("work"),
                       [sessions > 0 ? qsTr("%n sessions", "", sessions) : "",
                        seconds > 0 ? win.focusTime(seconds) : ""].filter(t => t).join("  ·  "), 8000)
        }
        function onWorkKept(seconds) {
            win.keptSeconds = seconds
            keptTimer.restart()
        }
    }
    Timer { id: keptTimer; interval: 4000 }

    Shortcut { sequence: "Space"; enabled: !win.typing; context: Qt.ApplicationShortcut; onActivated: win.primary() }
    Shortcut { sequence: "R"; enabled: !win.typing; context: Qt.ApplicationShortcut; onActivated: win.stop() }
    Shortcut { sequence: "S"; enabled: !win.typing; context: Qt.ApplicationShortcut; onActivated: win.skip() }
    Shortcut { sequence: "I"; enabled: !win.typing; context: Qt.ApplicationShortcut; onActivated: win.toggleImageMode() }
    Shortcut { sequence: "Left"; enabled: win.imageMode && !win.typing; context: Qt.ApplicationShortcut; onActivated: gallery.previous() }
    Shortcut { sequence: "Right"; enabled: win.imageMode && !win.typing; context: Qt.ApplicationShortcut; onActivated: gallery.next() }
    Shortcut { sequence: "P"; enabled: win.imageMode && !win.typing; context: Qt.ApplicationShortcut; onActivated: gallery.togglePin() }
    Shortcut { sequence: "H"; enabled: !win.typing; context: Qt.ApplicationShortcut; onActivated: history.open() }
    Shortcut { sequence: "F"; enabled: !win.typing; context: Qt.ApplicationShortcut; onActivated: win.toggleFullScreen() }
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
            visible: !win.imageMode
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

        // Image mode: the picture fills the window, under the bar and footer.
        Loader {
            id: imageStage
            anchors.fill: parent
            active: win.imageMode
            sourceComponent: ImageStage {
                calm: win.calm
                gutter: win.gutter
                topInset: topBar.y + topBar.height
                bottomInset: parent ? parent.height - footer.y : 0
                onFullScreenRequested: win.toggleFullScreen()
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
                onSkipRequested: win.skip()
                onStopRequested: win.stop()
            }
        }

        // Today's numbers on the left, the other screens on the right. The
        // timer's own controls sit under the ring.
        RowLayout {
            id: topBar
            // The buttons' own padding already stands off the edge.
            anchors { top: parent.top; left: parent.left; right: parent.right; topMargin: 14; leftMargin: win.gutter; rightMargin: win.gutter - 8 }
            spacing: 0
            opacity: win.chrome
            visible: opacity > 0.01

            Label {
                Layout.fillWidth: true
                elide: Text.ElideRight
                color: keptTimer.running ? win.tint : win.imageMode ? "#c4c7cd" : "#8a8f98"
                font.pixelSize: 13
                text: keptTimer.running ? qsTr("+%1 saved").arg(win.focusTime(win.keptSeconds)) : win.todayLabel()
            }
            component NavButton: ToolButton {
                font.pixelSize: 13
                focusPolicy: Qt.NoFocus
            }
            NavButton { text: win.imageMode ? qsTr("Timer") : qsTr("Pictures"); onClicked: win.toggleImageMode() }
            NavButton { text: qsTr("History"); onClicked: history.open() }
            NavButton { text: qsTr("Settings"); onClicked: settings.open() }
            NavButton { text: "?"; onClicked: win.helpVisible = true }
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
            anchors { top: problem.visible ? problem.bottom : topBar.bottom; bottom: footer.top; left: parent.left; right: parent.right; topMargin: 18; bottomMargin: 20; leftMargin: win.gutter; rightMargin: win.gutter }
        }

        ColumnLayout {
            visible: !win.imageMode
            anchors.centerIn: stage
            width: stage.width
            spacing: Math.round(Math.max(10, Math.min(stage.height * 0.04, 24)))

            // The phase's name, as big as the window allows.
            Text {
                id: nameLabel
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(win.width * 0.11, stage.height * 0.13, 80)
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
                Layout.preferredWidth: Math.max(120, Math.min(win.width * 0.74, stage.height - nameLabel.height - controls.height - 2 * parent.spacing))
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

                // The clock sits dead centre; the lines above and below hang
                // off it, so it never moves when they come and go.
                Text {
                    id: digits
                    anchors.centerIn: parent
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
                    anchors { horizontalCenter: parent.horizontalCenter; bottom: digits.top; bottomMargin: ring.width * 0.01 }
                    text: win.sessionLabel()
                    color: Qt.alpha(win.tint, 0.85)
                    font.pixelSize: Math.max(11, Math.round(ring.width * 0.038))
                    font.weight: Font.Bold
                    font.letterSpacing: 2
                }
                Text {
                    anchors { horizontalCenter: parent.horizontalCenter; top: digits.bottom; topMargin: ring.width * 0.01 }
                    text: pomo.running ? qsTr("Until %1").arg(Qt.formatTime(new Date(Date.now() + pomo.remainingMs), "HH:mm"))
                        : pomo.started ? qsTr("Paused") : qsTr("Space to start")
                    color: "#8a8f98"
                    font.pixelSize: Math.max(11, Math.round(ring.width * 0.038))
                }
            }

            // Both side buttons share a width and Stop is only dimmed when
            // there is nothing to stop, so the main button stays centred and nothing shifts.
            RowLayout {
                id: controls
                Layout.alignment: Qt.AlignHCenter
                spacing: 10
                readonly property real side: Math.max(stopButton.implicitWidth, skipButton.implicitWidth)

                PillButton {
                    id: stopButton
                    Layout.preferredWidth: controls.side
                    Layout.preferredHeight: 40
                    opacity: pomo.started ? 1 : 0.35
                    enabled: pomo.started
                    Behavior on opacity { NumberAnimation { duration: 150 } }
                    text: qsTr("Stop")
                    ToolTip.visible: hovered
                    ToolTip.delay: 400
                    ToolTip.text: qsTr("Start this phase over without saving the time")
                    onClicked: win.stop()
                }
                PillButton {
                    Layout.preferredWidth: 152
                    Layout.preferredHeight: 40
                    filled: true
                    tint: win.tint
                    font.pixelSize: 14
                    text: pomo.running ? qsTr("Pause") : pomo.started ? qsTr("Resume") : qsTr("Start")
                    onClicked: win.primary()
                }
                PillButton {
                    id: skipButton
                    Layout.preferredWidth: controls.side
                    Layout.preferredHeight: 40
                    text: qsTr("Skip")
                    ToolTip.visible: hovered
                    ToolTip.delay: 400
                    ToolTip.text: pomo.phase === "work" ? qsTr("Go to the break; the time worked is saved")
                                : pomo.phase === "short" ? qsTr("Go back to work") : qsTr("End the cycle")
                    onClicked: win.skip()
                }
            }
        }

        // The routine on the left, what's next on the right, and the whole
        // cycle underneath.
        ColumnLayout {
            id: footer
            anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter; bottomMargin: win.gutter }
            // Edge to edge over a picture, lined up with the clock.
            width: win.imageMode ? parent.width - 2 * win.gutter : Math.min(parent.width - 2 * win.gutter, 640)
            spacing: 12
            opacity: win.chrome
            visible: opacity > 0.01

            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                Rectangle {
                    id: routineChip
                    implicitWidth: chipRow.implicitWidth + 24
                    implicitHeight: 34
                    radius: Math.min(theme.radius, 17)
                    color: chipMouse.containsMouse || routineMenu.opened ? "#1c1d22" : win.imageMode ? "#8c0e0e10" : "transparent"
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
                            visible: win.width >= 520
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
                    text: pomo.phase === "long" ? qsTr("Next: end of the cycle")
                        : qsTr("Next: %1 · %2").arg(win.phaseLabel(next)).arg(qsTr("%1 min").arg(win.minutesOf(next)))
                    color: win.imageMode ? "#c4c7cd" : "#8a8f98"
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
            MenuItem { text: qsTr("Edit routines…"); onTriggered: { settings.expanded = pomo.routineIndex; settings.open() } }
        }

        EndFlash {
            id: flash
            anchors.fill: parent
            display: win.display
            onStartRequested: win.primary()
        }

        // Moving the pointer brings the chrome back for a moment. Qt also
        // sends hover events while things animate under a still pointer, so
        // only a real move counts.
        HoverHandler {
            cursorShape: win.calm ? Qt.BlankCursor : Qt.ArrowCursor
            property point last
            onPointChanged: {
                const p = point.scenePosition
                if (Math.abs(p.x - last.x) + Math.abs(p.y - last.y) < 3)
                    return
                last = p
                win.wake()
            }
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
        Label { width: parent.width; wrapMode: Text.Wrap; text: qsTr("The time already worked on %1 is saved, but the session stops here.").arg(pomo.routineName) }
        standardButtons: Dialog.Cancel | Dialog.Yes
        onAccepted: Qt.quit()
    }
}
