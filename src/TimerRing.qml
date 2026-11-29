import QtQuick
import QtQuick.Shapes

// The ring empties clockwise as the session runs, with a bright dot at its
// head so the movement reads even from across the room.
Item {
    id: ring
    property real progress: 0
    property color color: "white"
    property bool running: false

    readonly property real stroke: Math.max(4, width * 0.022)
    readonly property real r: (Math.min(width, height) - stroke) / 2 - head.width / 2
    readonly property real sweep: 360 * (1 - Math.max(0, Math.min(1, progress)))

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: "transparent"
            strokeColor: "#1f2126"
            strokeWidth: ring.stroke
            PathAngleArc {
                centerX: ring.width / 2; centerY: ring.height / 2
                radiusX: ring.r; radiusY: ring.r
                startAngle: 0; sweepAngle: 360
            }
        }
        ShapePath {
            fillColor: "transparent"
            strokeColor: ring.color
            strokeWidth: ring.stroke
            capStyle: ShapePath.RoundCap
            PathAngleArc {
                centerX: ring.width / 2; centerY: ring.height / 2
                radiusX: ring.r; radiusY: ring.r
                startAngle: -90; sweepAngle: ring.sweep
            }
        }
    }

    Rectangle {
        id: head
        readonly property real angle: (-90 + ring.sweep) * Math.PI / 180
        width: ring.stroke * 2.4; height: width; radius: width / 2
        x: ring.width / 2 + ring.r * Math.cos(angle) - width / 2
        y: ring.height / 2 + ring.r * Math.sin(angle) - height / 2
        color: ring.color
        visible: ring.sweep > 0.5
        scale: ring.running ? 1 : 0.7
        Behavior on scale { NumberAnimation { duration: 300; easing.type: Easing.OutBack } }
    }
}
