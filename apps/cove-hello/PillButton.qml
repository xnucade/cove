/* A large pill button for the welcome screens.
   kind: "solid" (white on dark, accent on light), "glass" (frosted, for the second choice). */
import QtQuick
import QtQuick.Controls.Basic
import "CoveTokens.js" as T

Button {
    id: b

    property string kind: "solid"
    property bool dark: true

    readonly property var p: dark ? T.dark : T.light
    readonly property bool solid: kind === "solid"
    readonly property color fillColor: solid ? (dark ? "#FFFFFF" : p.accent)
                                             : (dark ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.05))
    readonly property color textColor: solid ? (dark ? "#0B1430" : p.onAccent) : (dark ? "#FFFFFF" : p.text)

    implicitHeight: 52
    implicitWidth: Math.max(180, label.implicitWidth + 56)
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    font.family: T.font.ui.family
    font.pixelSize: 16
    font.weight: Font.DemiBold

    scale: down ? 0.97 : (hovered ? 1.02 : 1)
    Behavior on scale { NumberAnimation { duration: T.motion.normal; easing.type: Easing.OutCubic } }

    contentItem: Text {
        id: label
        text: b.text
        font: b.font
        color: b.textColor
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }

    background: Rectangle {
        radius: height / 2
        color: b.fillColor
        opacity: b.enabled ? 1 : 0.4
        border.width: b.solid ? 0 : 1
        border.color: b.dark ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(0, 0, 0, 0.10)

        // Focus ring, drawn outside the pill.
        Rectangle {
            anchors.fill: parent
            anchors.margins: -4
            radius: height / 2
            color: "transparent"
            border.width: 2
            border.color: b.dark ? Qt.rgba(1, 1, 1, 0.85) : b.p.accent
            visible: b.visualFocus
        }
        // Hover sheen.
        Rectangle {
            anchors.fill: parent
            radius: height / 2
            color: b.solid && !b.dark ? "#FFFFFF" : (b.dark && b.solid ? "#000000" : "#FFFFFF")
            opacity: b.down ? 0.10 : (b.hovered ? 0.06 : 0)
            Behavior on opacity { NumberAnimation { duration: T.motion.fast } }
        }
    }

    Keys.onReturnPressed: clicked()
    Keys.onEnterPressed: clicked()
    Accessible.name: text
}
