import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

// Totals and records for a chosen period, the last week as bars, a calendar
// of the last weeks, the split by routine, then every work session.
Drawer {
    id: panel
    edge: Qt.LeftEdge
    property var resolve
    property var formatDuration

    // In days; 0 is everything.
    property int period: 30
    property var stats: ({ sessions: 0, seconds: 0, days: [], routines: [], heat: [] })
    property var week: []
    // Long histories are listed a few weeks at a time.
    property int listed: 14
    // The session waiting for a second click before it is deleted.
    property int doomed: -1
    property string exported

    readonly property int weekMax: Math.max(1, ...week.map(d => d.seconds))

    Material.roundedScale: theme.radius
    background: Rectangle { color: "#141519" }

    function refresh() {
        doomed = -1
        stats = pomo.stats(period)
        week = pomo.history(7).reverse()
    }
    // Noon, so no time zone can push the day over midnight.
    function dateOf(iso) { return new Date(iso + "T12:00:00") }
    function longDate(iso) {
        const text = dateOf(iso).toLocaleDateString(Qt.locale(), "dddd d MMMM")
        return text.charAt(0).toUpperCase() + text.slice(1)
    }
    // Cut-short sessions add time but aren't counted, so a day can have none.
    function totals(sessions, seconds) {
        return (sessions > 0 ? qsTr("%n sessions", "", sessions) + " · " : "") + formatDuration(seconds)
    }
    function dayTitle(iso) {
        if (week.length > 1 && iso === week[week.length - 1].date)
            return qsTr("Today")
        if (week.length > 1 && iso === week[week.length - 2].date)
            return qsTr("Yesterday")
        return longDate(iso)
    }

    onAboutToShow: { listed = 14; exported = ""; refresh() }
    onPeriodChanged: { listed = 14; refresh() }
    Connections { target: pomo; function onHistoryChanged() { if (panel.opened) panel.refresh() } }
    Connections { target: translator; function onChanged() { panel.refresh() } }

    component SectionTitle: Label {
        Layout.leftMargin: 20
        Layout.topMargin: 28
        Layout.bottomMargin: 10
        font.pixelSize: 12
        font.weight: Font.Bold
        font.letterSpacing: 1.5
        color: "#8a8f98"
    }

    component Figure: Rectangle {
        property alias value: number.text
        property alias label: caption.text
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        implicitHeight: 62
        radius: Math.min(6, theme.radius)
        color: "#1b1c21"
        Column {
            anchors.centerIn: parent
            width: parent.width - 8
            Text {
                id: number
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                fontSizeMode: Text.HorizontalFit
                color: "#f2f3f5"
                font.pixelSize: 19
                font.weight: Font.Bold
            }
            Text {
                id: caption
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                color: "#8a8f98"
                font.pixelSize: 11
            }
        }
    }

    ScrollView {
        anchors.fill: parent
        contentWidth: availableWidth
        clip: true

        ColumnLayout {
            width: parent.width
            spacing: 0

            Label {
                Layout.margins: 20
                Layout.bottomMargin: 10
                text: qsTr("History")
                font.pixelSize: 22
                font.weight: Font.Bold
            }

            RowLayout {
                Layout.leftMargin: 20
                Layout.rightMargin: 20
                spacing: 6
                Repeater {
                    model: [[7, qsTr("7 days")], [30, qsTr("30 days")], [365, qsTr("1 year")], [0, qsTr("All")]]
                    PillButton {
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        leftPadding: 4
                        rightPadding: 4
                        text: modelData[1]
                        filled: panel.period === modelData[0]
                        onClicked: panel.period = modelData[0]
                    }
                }
            }

            GridLayout {
                Layout.fillWidth: true
                Layout.margins: 20
                Layout.topMargin: 12
                Layout.bottomMargin: 0
                columns: 3
                columnSpacing: 8
                rowSpacing: 8

                Figure { label: qsTr("Focus time"); value: panel.formatDuration(panel.stats.seconds) }
                Figure { label: qsTr("Sessions"); value: panel.stats.sessions }
                Figure { label: qsTr("Active days"); value: panel.stats.activeDays || 0 }
                Figure { label: qsTr("Per active day"); value: panel.formatDuration(panel.stats.average || 0) }
                Figure { label: qsTr("Current streak"); value: qsTr("%n days", "", panel.stats.streak || 0) }
                Figure { label: qsTr("Longest streak"); value: qsTr("%n days", "", panel.stats.longestStreak || 0) }
            }
            Label {
                Layout.fillWidth: true
                Layout.leftMargin: 20
                Layout.rightMargin: 20
                Layout.topMargin: 8
                visible: !!panel.stats.bestDate
                wrapMode: Text.Wrap
                color: "#8a8f98"
                font.pixelSize: 12
                text: panel.stats.bestDate ? qsTr("Best day: %1 · %2").arg(panel.longDate(panel.stats.bestDate))
                                                .arg(panel.formatDuration(panel.stats.bestSeconds)) : ""
            }

            // The week, one bar per day, today on the right.
            SectionTitle { text: qsTr("LAST 7 DAYS") }
            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 20
                Layout.rightMargin: 20
                Layout.preferredHeight: 130
                spacing: 8

                Repeater {
                    model: panel.week
                    ColumnLayout {
                        required property var modelData
                        required property int index
                        readonly property bool today: index === panel.week.length - 1
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 6

                        Label {
                            Layout.alignment: Qt.AlignHCenter
                            text: modelData.seconds > 0 ? Math.round(modelData.seconds / 60) + "′" : ""
                            color: "#8a8f98"
                            font.pixelSize: 11
                        }
                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Rectangle {
                                anchors.bottom: parent.bottom
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: Math.min(parent.width, 28)
                                height: Math.max(3, parent.height * modelData.seconds / panel.weekMax)
                                radius: Math.min(4, theme.radius)
                                color: modelData.seconds === 0 ? "#24262c" : today ? theme.accent : "#4a4e57"
                            }
                        }
                        Label {
                            Layout.alignment: Qt.AlignHCenter
                            text: Qt.locale().dayName(panel.dateOf(modelData.date).getDay(), Locale.ShortFormat)
                            color: today ? "#f2f3f5" : "#8a8f98"
                            font.pixelSize: 12
                            font.weight: today ? Font.Bold : Font.Normal
                        }
                    }
                }
            }

            // A column per week, Monday on top; brighter means more focus.
            SectionTitle { text: qsTr("LAST 20 WEEKS") }
            Grid {
                id: calendar
                Layout.leftMargin: 20
                flow: Grid.TopToBottom
                rows: 7
                spacing: 3
                readonly property real cell: Math.max(6, Math.min(18, Math.floor((panel.width - 40) / 20) - spacing))

                Repeater {
                    model: panel.stats.heat
                    Rectangle {
                        required property var modelData
                        width: calendar.cell
                        height: calendar.cell
                        radius: 2
                        color: modelData.seconds === 0 ? "#22242a"
                             : Qt.alpha(theme.accent, 0.3 + 0.7 * modelData.seconds / panel.stats.heatMax)
                        HoverHandler { id: hover }
                        ToolTip.visible: hover.hovered
                        ToolTip.text: panel.longDate(modelData.date) + " · " + panel.formatDuration(modelData.seconds)
                    }
                }
            }

            SectionTitle { visible: panel.stats.routines.length > 0; text: qsTr("BY ROUTINE") }
            Repeater {
                model: panel.stats.routines
                ColumnLayout {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.leftMargin: 20
                    Layout.rightMargin: 20
                    Layout.bottomMargin: 8
                    spacing: 4
                    RowLayout {
                        Layout.fillWidth: true
                        Label {
                            Layout.fillWidth: true
                            text: modelData.name
                            elide: Text.ElideRight
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                        }
                        Label {
                            text: panel.totals(modelData.sessions, modelData.seconds)
                                  + " · " + Math.round(100 * modelData.seconds / Math.max(1, panel.stats.seconds)) + " %"
                            color: "#8a8f98"
                            font.pixelSize: 12
                        }
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 5
                        radius: 2
                        color: "#22242a"
                        Rectangle {
                            width: parent.width * modelData.seconds / Math.max(1, panel.stats.seconds)
                            height: parent.height
                            radius: 2
                            color: panel.resolve(modelData.color)
                        }
                    }
                }
            }

            SectionTitle { text: qsTr("SESSIONS") }
            Label {
                Layout.fillWidth: true
                Layout.leftMargin: 20
                Layout.rightMargin: 20
                visible: panel.stats.days.length === 0
                wrapMode: Text.Wrap
                color: "#6c7079"
                text: qsTr("Finish a work session and it shows up here.")
            }

            Repeater {
                model: panel.stats.days.slice(0, panel.listed)
                ColumnLayout {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.leftMargin: 20
                    Layout.rightMargin: 20
                    Layout.bottomMargin: 14
                    spacing: 2

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.bottomMargin: 4
                        Label {
                            Layout.fillWidth: true
                            text: panel.dayTitle(modelData.date)
                            elide: Text.ElideRight
                            font.weight: Font.Bold
                            font.pixelSize: 14
                        }
                        Label {
                            text: panel.totals(modelData.finished, modelData.seconds)
                            color: "#8a8f98"
                            font.pixelSize: 12
                        }
                    }

                    Repeater {
                        model: modelData.sessions
                        Rectangle {
                            id: row
                            required property var modelData
                            readonly property bool doomed: panel.doomed === modelData.id
                            Layout.fillWidth: true
                            implicitHeight: 34
                            radius: Math.min(4, theme.radius)
                            color: doomed ? "#3a1f26" : "#1b1c21"
                            HoverHandler { id: over }
                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 4
                                spacing: 10
                                Rectangle { width: 8; height: 8; radius: 4; color: panel.resolve(row.modelData.color) }
                                Label {
                                    text: row.modelData.start + " – " + row.modelData.end
                                    color: "#8a8f98"
                                    font.pixelSize: 13
                                    font.features: { "tnum": 1 }
                                }
                                Label {
                                    Layout.fillWidth: true
                                    text: row.modelData.name
                                    elide: Text.ElideRight
                                    font.weight: Font.DemiBold
                                    font.pixelSize: 13
                                }
                                Label {
                                    visible: row.modelData.partial
                                    text: qsTr("cut short")
                                    color: "#6c7079"
                                    font.pixelSize: 12
                                }
                                Label {
                                    text: Math.round(row.modelData.seconds / 60) + " min"
                                    color: "#8a8f98"
                                    font.pixelSize: 13
                                }
                                ToolButton {
                                    Layout.preferredHeight: 30
                                    text: row.doomed ? qsTr("Delete?") : "✕"
                                    opacity: over.hovered || row.doomed ? 1 : 0.25
                                    font.pixelSize: 12
                                    onClicked: {
                                        if (row.doomed)
                                            pomo.removeSession(row.modelData.id)
                                        else
                                            panel.doomed = row.modelData.id
                                    }
                                }
                            }
                        }
                    }
                }
            }

            PillButton {
                Layout.alignment: Qt.AlignHCenter
                visible: panel.stats.days.length > panel.listed
                text: qsTr("Show older days")
                onClicked: panel.listed += 14
            }
            PillButton {
                Layout.leftMargin: 20
                Layout.topMargin: 12
                text: qsTr("Export to CSV")
                onClicked: {
                    const path = pomo.exportHistory()
                    panel.exported = path ? qsTr("Saved to %1").arg(path) : qsTr("Can't write the CSV file")
                }
            }
            Label {
                Layout.fillWidth: true
                Layout.leftMargin: 20
                Layout.rightMargin: 20
                Layout.bottomMargin: 20
                wrapMode: Text.WrapAnywhere
                text: panel.exported
                color: "#8a8f98"
                font.pixelSize: 12
            }
        }
    }
}
