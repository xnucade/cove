/* The Cove mark drawn live from the logo geometry in CoveTokens.js, so it can animate:
   the disc fades and settles in, the waves draw themselves on, and a soft glow sits behind.
   fill and draw are 0..1; set them from an animation. */
import QtQuick
import QtQuick.Shapes
import "CoveTokens.js" as T

Item {
    id: mark

    property real size: 120
    property real fill: 1          // disc opacity
    property real draw: 1          // wave progress; each wave starts a little after the one above
    property real glow: 0.6        // halo strength
    property real breathe: 0       // 0..1, a gentle pulse of the halo (busy screens)

    implicitWidth: size
    implicitHeight: size

    readonly property real k: size / T.logo.viewBox
    readonly property var b: T.brand

    function tint(c, a) {
        const q = Qt.lighter(c, 1);
        return Qt.rgba(q.r, q.g, q.b, a);
    }

    // Halo: a wide radial wash in the light brand blue.
    Shape {
        id: halo
        readonly property real r: mark.size * (1.25 + 0.08 * mark.breathe)
        width: r * 2
        height: r * 2
        anchors.centerIn: parent
        opacity: mark.glow * mark.fill
        visible: opacity > 0
        ShapePath {
            strokeWidth: -1
            strokeColor: "transparent"
            fillGradient: RadialGradient {
                centerX: halo.r; centerY: halo.r; centerRadius: halo.r
                focalX: halo.r; focalY: halo.r; focalRadius: 0
                GradientStop { position: 0.0; color: mark.tint(mark.b.shallow, 0.55) }
                GradientStop { position: 0.35; color: mark.tint(mark.b.shallow, 0.18) }
                GradientStop { position: 1.0; color: mark.tint(mark.b.shallow, 0) }
            }
            startX: 0; startY: 0
            PathLine { x: halo.width; y: 0 }
            PathLine { x: halo.width; y: halo.height }
            PathLine { x: 0; y: halo.height }
            PathLine { x: 0; y: 0 }
        }
    }

    // Everything below is drawn on the logo's 64-unit grid and scaled up.
    Item {
        width: T.logo.viewBox
        height: T.logo.viewBox
        scale: mark.k
        transformOrigin: Item.TopLeft

        Shape {
            anchors.fill: parent
            opacity: mark.fill
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeWidth: -1
                strokeColor: "transparent"
                fillGradient: LinearGradient {
                    x1: 0; y1: T.logo.circle.cy - T.logo.circle.r
                    x2: 0; y2: T.logo.circle.cy + T.logo.circle.r
                    GradientStop { position: 0; color: mark.b.shallow }
                    GradientStop { position: 1; color: mark.b.deep }
                }
                PathAngleArc {
                    centerX: T.logo.circle.cx; centerY: T.logo.circle.cy
                    radiusX: T.logo.circle.r; radiusY: T.logo.circle.r
                    startAngle: 0; sweepAngle: 360
                }
            }
        }

        Repeater {
            model: T.logo.waves
            Shape {
                id: wave
                anchors.fill: parent
                readonly property int count: T.logo.waves.length
                // Waves overlap in time: wave i runs over [i*0.25, i*0.25 + 0.75] of draw.
                readonly property real start: index * 0.25
                readonly property real p: Math.max(0, Math.min(1, (mark.draw - start) / (1 - 0.25 * (count - 1))))
                // Dash lengths are in stroke widths.
                readonly property real units: modelData.length / modelData.width
                opacity: modelData.opacity
                visible: p > 0
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: "transparent"
                    strokeColor: mark.b.foam
                    strokeWidth: modelData.width
                    capStyle: ShapePath.RoundCap
                    joinStyle: ShapePath.RoundJoin
                    strokeStyle: wave.p < 1 ? ShapePath.DashLine : ShapePath.SolidLine
                    dashPattern: [wave.units + 1, wave.units + 1]
                    dashOffset: (wave.units + 1) * (1 - wave.p)
                    PathSvg { path: modelData.d }
                }
            }
        }
    }
}
