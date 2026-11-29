import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

// The last week as bars, then every finished work session of the last 30
// days, newest first.
Drawer {
    id: panel
    edge: Qt.LeftEdge
    property var resolve
    property var formatDuration
    property var days: []

    readonly property var week: days.slice(0, 7).reverse()
    readonly property int weekSeconds: week.reduce((sum, d) => sum + d.seconds, 0)
    readonly property int weekSessions: week.reduce((sum, d) => sum + d.sessions.length, 0)
    readonly property int weekMax: Math.max(1, ...week.map(d => d.seconds))
    readonly property var activeDays: days.filter(d => d.sessions.length > 0)

    Material.roundedScale: theme.radius
    background: Rectangle { color: "#141519" }

    function refresh() { days = pomo.history(30) }
    // Noon, so no time zone can push the day over midnight.
    function dateOf(iso) { return new Date(iso + "T12:00:00") }
    function dayTitle(index, iso) {
        if (iso === days[0].date)
            return qsTr("Today")
        if (days.length > 1 && iso === days[1].date)
            return qsTr("Yesterday")
        const text = dateOf(iso).toLocaleDateString(Qt.locale(), "dddd d MMMM")
        return text.charAt(0).toUpperCase() + text.slice(1)
    }

    onAboutToShow: refresh()
    Connections { target: pomo; function onHistoryChanged() { if (panel.opened) panel.refresh() } }
    Connections { target: translator; function onChanged() { panel.refresh() } }

    ScrollView {
        anchors.fill: parent
        contentWidth: availableWidth
        clip: true

        ColumnLayout {
            width: parent.width
            spacing: 0

            Label {
                Layout.margins: 20
                Layout.bottomMargin: 4
                text: qsTr("History")
                font.pixelSize: 22
                font.weight: Font.Bold
            }
            Label {
                Layout.leftMargin: 20
                color: "#8a8f98"
                font.pixelSize: 13
                text: panel.weekSessions === 0 ? qsTr("Nothing this week yet")
                    : qsTr("This week: %1 · %2").arg(qsTr("%n sessions", "", panel.weekSessions))
                                                .arg(panel.formatDuration(panel.weekSeconds))
            }

            // The week, one bar per day, today on the right.
            RowLayout {
                Layout.fillWidth: true
                Layout.margins: 20
                Layout.preferredHeight: 150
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

            Label {
                Layout.fillWidth: true
                Layout.margins: 20
                visible: panel.activeDays.length === 0
                wrapMode: Text.Wrap
                color: "#6c7079"
                text: qsTr("Finish a work session and it shows up here.")
            }

            Repeater {
                model: panel.activeDays
                ColumnLayout {
                    required property var modelData
                    required property int index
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
                            text: panel.dayTitle(index, modelData.date)
                            font.weight: Font.Bold
                            font.pixelSize: 14
                        }
                        Label {
                            text: qsTr("%n sessions", "", modelData.sessions.length) + " · " + panel.formatDuration(modelData.seconds)
                            color: "#8a8f98"
                            font.pixelSize: 12
                        }
                    }

                    Repeater {
                        model: modelData.sessions
                        Rectangle {
                            required property var modelData
                            Layout.fillWidth: true
                            implicitHeight: 34
                            radius: Math.min(4, theme.radius)
                            color: "#1b1c21"
                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                spacing: 12
                                Rectangle { width: 8; height: 8; radius: 4; color: panel.resolve(modelData.color) }
                                Label {
                                    text: modelData.start + " – " + modelData.end
                                    color: "#8a8f98"
                                    font.pixelSize: 13
                                    font.features: { "tnum": 1 }
                                }
                                Label {
                                    Layout.fillWidth: true
                                    text: modelData.name
                                    elide: Text.ElideRight
                                    font.weight: Font.DemiBold
                                    font.pixelSize: 13
                                }
                                Label {
                                    text: Math.round(modelData.seconds / 60) + " min"
                                    color: "#8a8f98"
                                    font.pixelSize: 13
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
