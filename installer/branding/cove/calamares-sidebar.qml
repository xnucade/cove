/* Cove installer: the bar across the top (branding.desc: sidebar: qml,top).
   The Cove mark on the left, the steps in the middle with a thin track that fills as you go. */
import io.calamares.ui 1.0
import io.calamares.core 1.0

import QtQuick
import "CoveUi.js" as U

Rectangle {
    id: bar
    color: U.bg
    height: 76
    implicitHeight: 76

    readonly property int current: ViewManager.currentStepIndex

    Row {
        id: brand
        anchors.left: parent.left
        anchors.leftMargin: 28
        anchors.verticalCenter: parent.verticalCenter
        spacing: 10
        CoveMark { size: 28; glow: 0; anchors.verticalCenter: parent.verticalCenter }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "Cove"
            color: U.ink
            font.family: U.font
            font.pixelSize: 17
            font.weight: Font.DemiBold
            font.letterSpacing: -0.2
        }
    }

    Item {
        id: stepsBox
        anchors.centerIn: parent
        width: steps.width
        height: steps.height + 14
        visible: bar.width > brand.width * 2 + steps.width + 40

        Row {
            id: steps
            spacing: 26
            Repeater {
                id: stepRepeater
                model: ViewManager
                Item {
                    id: step
                    required property int index
                    required property string display
                    readonly property bool isCurrent: index === bar.current
                    readonly property bool isDone: index < bar.current
                    width: stepLabel.implicitWidth + (isDone ? 20 : 0)
                    height: 22
                    Behavior on width { NumberAnimation { duration: U.normal; easing.type: Easing.OutCubic } }

                    CoveIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        kind: "check"
                        size: 14
                        weight: 2.4
                        color: U.accent
                        opacity: step.isDone ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: U.normal } }
                    }
                    Text {
                        id: stepLabel
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: step.display
                        color: step.isCurrent ? U.ink : step.isDone ? U.inkSoft : U.inkFaint
                        font.family: U.font
                        font.pixelSize: 14
                        font.weight: step.isCurrent ? Font.DemiBold : Font.Medium
                        Behavior on color { ColorAnimation { duration: U.normal } }
                    }
                }
            }
        }

        // Track under the steps; the fill ends under the middle of the current step.
        Rectangle {
            id: track
            anchors.bottom: parent.bottom
            width: parent.width
            height: 3
            radius: 1.5
            color: U.line
            Rectangle {
                height: parent.height
                radius: parent.radius
                color: U.accent
                width: {
                    const item = stepRepeater.itemAt(bar.current);
                    return item ? item.x + item.width / 2 : 0;
                }
                Behavior on width { NumberAnimation { duration: 520; easing.type: Easing.InOutCubic } }
            }
        }
    }

    // Compact fallback for narrow windows: "Step 3 of 8 · Keyboard".
    Text {
        anchors.centerIn: parent
        visible: !stepsBox.visible
        text: qsTr("Step %1 of %2").arg(bar.current + 1).arg(stepRepeater.count)
        color: U.inkSoft
        font.family: U.font
        font.pixelSize: 14
    }
}
