import QtQuick

// The whole cycle on one line: a block per work session and per break, each
// as wide as it is long. Finished blocks are filled, the current one fills as
// the clock runs, and the rest wait in grey.
Item {
    id: bar
    property int sessions: 4
    property int session: 1
    property string phase: "work"
    property real progress: 0
    property int work: 25
    property int shortBreak: 5
    property int longBreak: 15
    property var colorFor: phase => "white"

    readonly property real gap: 4
    readonly property var blocks: {
        const list = []
        for (let k = 1; k <= sessions; ++k) {
            list.push({ phase: "work", minutes: work })
            list.push(k < sessions ? { phase: "short", minutes: shortBreak } : { phase: "long", minutes: longBreak })
        }
        return list
    }
    readonly property int current: phase === "work" ? 2 * (session - 1)
                                 : phase === "short" ? 2 * (session - 1) + 1 : 2 * sessions - 1
    readonly property real totalMinutes: blocks.reduce((sum, b) => sum + b.minutes, 0)

    implicitHeight: 10

    Row {
        anchors.fill: parent
        spacing: bar.gap

        Repeater {
            model: bar.blocks.length
            Rectangle {
                id: block
                required property int index
                readonly property var info: bar.blocks[index]
                readonly property color tint: bar.colorFor(info.phase)
                width: Math.max(4, (bar.width - bar.gap * (bar.blocks.length - 1)) * info.minutes / bar.totalMinutes)
                height: bar.height
                radius: Math.min(4, theme.radius)
                color: index === bar.current ? Qt.alpha(tint, 0.22) : "#1f2126"
                clip: true

                Rectangle {
                    height: parent.height
                    radius: parent.radius
                    color: block.tint
                    opacity: block.index < bar.current ? 0.75 : 1
                    width: block.index < bar.current ? parent.width
                         : block.index === bar.current ? parent.width * bar.progress : 0
                }
            }
        }
    }
}
