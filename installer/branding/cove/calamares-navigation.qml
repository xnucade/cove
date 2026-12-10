/* Cove installer: the bar along the bottom (branding.desc: navigation: qml,bottom).
   Cancel on the left; Back and Continue on the right. Hidden while installing and on the
   last screen, which has its own buttons. */
import io.calamares.ui 1.0
import io.calamares.core 1.0

import QtQuick
import QtQuick.Layouts
import "CoveUi.js" as U

Rectangle {
    id: nav
    color: U.bg
    height: 88
    implicitHeight: 88

    // Calamares labels carry "&" accelerators; drop them for display.
    function clean(s) { return (s || "").replace(/&(?!&)/g, ""); }

    readonly property bool lastStep: ViewManager.currentStepIndex >= ViewManager.rowCount() - 1

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 28
        anchors.rightMargin: 28
        spacing: 12
        visible: !nav.lastStep

        CoveButton {
            kind: "quiet"
            text: nav.clean(ViewManager.quitLabel)
            visible: ViewManager.quitVisible
            enabled: ViewManager.quitEnabled
            onClicked: ViewManager.quit()
        }

        Item { Layout.fillWidth: true }

        CoveButton {
            kind: "secondary"
            text: nav.clean(ViewManager.backLabel)
            // nothing to go back to on the first step
            visible: ViewManager.backAndNextVisible && (ViewManager.backEnabled || ViewManager.currentStepIndex > 0)
            enabled: ViewManager.backEnabled
            onClicked: ViewManager.back()
        }
        CoveButton {
            id: next
            kind: "primary"
            Layout.preferredWidth: Math.max(implicitWidth, 150)
            text: nav.clean(ViewManager.nextLabel)
            visible: ViewManager.backAndNextVisible
            enabled: ViewManager.nextEnabled
            onClicked: ViewManager.next()
        }
    }
}
