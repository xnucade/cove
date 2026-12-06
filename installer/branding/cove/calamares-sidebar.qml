/* Cove installer: step list on the left. Colours and sizes come from CoveTokens.js (generated). */
import io.calamares.ui 1.0
import io.calamares.core 1.0

import QtQuick
import QtQuick.Layouts
import "CoveTokens.js" as T

Rectangle {
    id: sidebar
    readonly property var p: T.light
    color: p.chrome
    width: 232

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 20
        spacing: 4

        Image {
            Layout.alignment: Qt.AlignLeft
            Layout.bottomMargin: 28
            source: "file:/" + Branding.imagePath(Branding.ProductLogo)
            sourceSize.width: 44
            sourceSize.height: 44
            Accessible.name: "Cove"
        }

        Repeater {
            model: ViewManager
            Rectangle {
                readonly property bool current: index === ViewManager.currentStepIndex
                readonly property bool done: index < ViewManager.currentStepIndex
                Layout.fillWidth: true
                height: 36
                radius: T.radius.control
                color: current ? p.accent : "transparent"
                Behavior on color { ColorAnimation { duration: T.motion.fast } }

                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    anchors.leftMargin: 12
                    spacing: 10
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 8; height: 8; radius: 4
                        color: current ? p.onAccent : (done ? p.accent : p.border)
                    }
                    Text {
                        text: display
                        color: current ? p.onAccent : (done ? p.chromeText : p.textSecondary)
                        font.family: T.font.ui.family
                        font.pointSize: T.font.ui.size + 1
                        font.weight: current ? Font.DemiBold : Font.Normal
                    }
                }
            }
        }

        Item { Layout.fillHeight: true }

        Text {
            Layout.fillWidth: true
            text: Branding.string(Branding.VersionedName)
            color: p.textSecondary
            font.family: T.font.small.family
            font.pointSize: T.font.small.size + 1
            wrapMode: Text.WordWrap
        }
    }
}
