/* Cove aurora: slow-drifting light in the brand colours, the backdrop of the intro, the live
   welcome, the installer's busy screen and the first-login welcome. Soft radial washes only,
   rendered at a fraction of the screen size and scaled up, so it stays cheap on a software
   renderer too. */
import QtQuick
import QtQuick.Shapes
import "CoveTokens.js" as T

Item {
    id: root

    property bool dark: true
    // 0 = only the base gradient, 1 = full colour. The intro fades it in.
    property real intensity: 1
    property bool running: visible && intensity > 0
    // Slow, constant drift. One full cycle of every wash is 60 s.
    property real phase: 0

    readonly property var b: T.brand
    readonly property color base0: dark ? "#04070F" : "#F7F8FC"
    readonly property color base1: dark ? "#0A1230" : "#EAF0FB"

    function tint(c, a) {
        const q = Qt.lighter(c, 1);
        return Qt.rgba(q.r, q.g, q.b, a);
    }

    NumberAnimation on phase {
        from: 0; to: 1
        duration: 60000
        loops: Animation.Infinite
        running: root.running
    }

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: root.base0 }
            GradientStop { position: 1; color: root.base1 }
        }
    }

    // Washes: colour, strength, size (fraction of the longer side), home position (fractions),
    // drift radius (fractions) and how many times it circles per cycle.
    readonly property var washes: dark ? [
        { c: b.deep,    a: 0.95, s: 0.85, x: 0.18, y: 0.78, rx: 0.10, ry: 0.06, f: 1, p: 0.00 },
        { c: b.shallow, a: 0.55, s: 0.70, x: 0.78, y: 0.22, rx: 0.08, ry: 0.10, f: 2, p: 0.30 },
        { c: "#6B4BE0", a: 0.45, s: 0.65, x: 0.62, y: 0.86, rx: 0.12, ry: 0.05, f: 1, p: 0.55 },
        { c: b.coral,   a: 0.28, s: 0.50, x: 0.90, y: 0.70, rx: 0.06, ry: 0.08, f: 3, p: 0.10 },
        { c: "#2EC4D6", a: 0.30, s: 0.55, x: 0.10, y: 0.18, rx: 0.07, ry: 0.07, f: 2, p: 0.75 }
    ] : [
        { c: b.shallow, a: 0.40, s: 0.85, x: 0.15, y: 0.85, rx: 0.10, ry: 0.06, f: 1, p: 0.00 },
        { c: "#8C7BFF", a: 0.24, s: 0.70, x: 0.82, y: 0.18, rx: 0.08, ry: 0.10, f: 2, p: 0.30 },
        { c: "#5ED3E0", a: 0.26, s: 0.60, x: 0.65, y: 0.92, rx: 0.12, ry: 0.05, f: 1, p: 0.55 },
        { c: b.coral,   a: 0.14, s: 0.50, x: 0.92, y: 0.65, rx: 0.06, ry: 0.08, f: 3, p: 0.10 },
        { c: b.sand,    a: 0.55, s: 0.55, x: 0.08, y: 0.12, rx: 0.07, ry: 0.07, f: 2, p: 0.75 }
    ]

    Item {
        id: washLayer
        anchors.fill: parent
        opacity: root.intensity
        visible: opacity > 0
        // Gradients have no detail to lose: draw small, scale up.
        layer.enabled: true
        layer.smooth: true
        layer.textureSize: Qt.size(Math.max(64, width / 4), Math.max(64, height / 4))

        Repeater {
            model: root.washes
            Shape {
                id: wash
                readonly property real side: Math.max(root.width, root.height)
                readonly property real r: side * modelData.s / 2
                readonly property real angle: 2 * Math.PI * (root.phase * modelData.f + modelData.p)
                width: r * 2
                height: r * 2
                x: root.width * (modelData.x + modelData.rx * Math.cos(angle)) - r
                y: root.height * (modelData.y + modelData.ry * Math.sin(angle)) - r
                ShapePath {
                    strokeWidth: -1
                    strokeColor: "transparent"
                    fillGradient: RadialGradient {
                        centerX: wash.r; centerY: wash.r; centerRadius: wash.r
                        focalX: wash.r; focalY: wash.r; focalRadius: 0
                        GradientStop { position: 0.0; color: root.tint(modelData.c, modelData.a) }
                        GradientStop { position: 0.45; color: root.tint(modelData.c, modelData.a * 0.45) }
                        GradientStop { position: 1.0; color: root.tint(modelData.c, 0) }
                    }
                    startX: 0; startY: 0
                    PathLine { x: wash.width; y: 0 }
                    PathLine { x: wash.width; y: wash.height }
                    PathLine { x: 0; y: wash.height }
                    PathLine { x: 0; y: 0 }
                }
            }
        }
    }
}
