/* Cove installer: Back / Continue on the right, Cancel on the left (hidden while installing). */
import io.calamares.ui 1.0
import io.calamares.core 1.0

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "CoveTokens.js" as T

Rectangle {
    id: nav
    readonly property var p: T.light
    color: p.surface
    height: 72

    Rectangle { anchors.top: parent.top; width: parent.width; height: 1; color: p.border }

    component CoveButton: Button {
        id: b
        // Inline components cannot see the outer file's ids, so the palette comes in here.
        readonly property var p: T.light
        property bool primary: false
        implicitHeight: 38
        implicitWidth: Math.max(112, contentItem.implicitWidth + 36)
        font.family: T.font.ui.family
        font.pointSize: T.font.ui.size + 1
        contentItem: Text {
            text: b.text
            font: b.font
            color: !b.enabled ? b.p.textDisabled : (b.primary ? b.p.onAccent : b.p.text)
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
            radius: T.radius.control
            color: b.primary ? (b.down ? Qt.darker(b.p.accent, 1.15) : (b.hovered ? b.p.accentHover : b.p.accent))
                             : (b.down ? b.p.chrome : b.p.surface)
            opacity: b.enabled ? 1 : 0.5
            border.width: b.visualFocus ? 2 : (b.primary ? 0 : 1)
            border.color: b.visualFocus ? (b.primary ? b.p.onAccent : b.p.accent) : b.p.border
            Behavior on color { ColorAnimation { duration: T.motion.fast } }
        }
        Accessible.role: Accessible.Button
        Accessible.name: text
        Keys.onReturnPressed: clicked()
        Keys.onEnterPressed: clicked()
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 24
        anchors.rightMargin: 24
        spacing: 12

        CoveButton {
            text: ViewManager.quitLabel
            visible: ViewManager.quitVisible && ViewManager.currentStepIndex < ViewManager.rowCount() - 1
            enabled: ViewManager.quitEnabled
            onClicked: ViewManager.quit()
            ToolTip.visible: hovered
            ToolTip.delay: 800
            ToolTip.text: ViewManager.quitTooltip
        }

        Item { Layout.fillWidth: true }

        CoveButton {
            text: ViewManager.backLabel
            enabled: ViewManager.backEnabled
            visible: ViewManager.backAndNextVisible
            onClicked: ViewManager.back()
        }
        CoveButton {
            primary: true
            text: ViewManager.nextLabel
            enabled: ViewManager.nextEnabled
            visible: ViewManager.backAndNextVisible
            onClicked: ViewManager.next()
        }
    }
}
