/* Installer button. kind: "primary" (accent pill), "secondary" (white pill with a hairline),
   "quiet" (text only). */
import QtQuick
import QtQuick.Controls.Basic
import "CoveUi.js" as U

Button {
    id: b

    property string kind: "secondary"
    readonly property bool primary: kind === "primary"
    readonly property bool quiet: kind === "quiet"

    implicitHeight: U.controlHeight
    implicitWidth: Math.max(quiet ? 0 : 120, label.implicitWidth + (quiet ? 24 : 44))
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    font.family: U.font
    font.pixelSize: 15
    font.weight: primary ? Font.DemiBold : Font.Medium

    contentItem: Text {
        id: label
        text: b.text
        font: b.font
        color: !b.enabled ? U.inkFaint : b.primary ? U.onAccent : b.quiet ? U.accent : U.ink
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }

    background: Rectangle {
        radius: height / 2
        color: b.primary ? (b.enabled ? (b.down ? Qt.darker(U.accent, 1.12) : b.hovered ? U.accentHover : U.accent) : U.line)
             : b.quiet ? (b.hovered ? U.accentSoft : "transparent")
             : (b.down ? U.bg : b.hovered ? "#FBFCFE" : U.card)
        border.width: b.primary || b.quiet ? 0 : 1
        border.color: b.hovered ? U.lineStrong : U.line
        Behavior on color { ColorAnimation { duration: U.fast } }

        Rectangle {
            anchors.fill: parent
            anchors.margins: -4
            radius: height / 2
            color: "transparent"
            border.width: 3
            border.color: Qt.rgba(36 / 255, 87 / 255, 214 / 255, 0.28)
            visible: b.visualFocus
        }
    }

    scale: down ? 0.98 : 1
    Behavior on scale { NumberAnimation { duration: U.fast; easing.type: Easing.OutCubic } }

    Keys.onReturnPressed: clicked()
    Keys.onEnterPressed: clicked()
    Accessible.role: Accessible.Button
    Accessible.name: text
}
