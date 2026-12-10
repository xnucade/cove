/* Installer · Done: a check draws itself, then "Restart now" or "Keep exploring".
   If the install failed, says so plainly and shows the details.
   `config` is Calamares' finished Config (failed, failureMessage, failureDetails,
   doRestart(bool)); ViewManager.quit() closes the installer. */
import io.calamares.core 1.0
import io.calamares.ui 1.0

import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Shapes
import "CoveUi.js" as U

Item {
    id: page

    readonly property bool failed: config.failed

    function onActivate() { play.restart(); }
    function onLeave() { }

    Rectangle { anchors.fill: parent; color: U.bg }
    Aurora {
        anchors.fill: parent
        dark: false
        intensity: page.failed ? 0.4 : 1
        opacity: 0
        NumberAnimation on opacity { id: wake; running: false; to: 1; duration: 1600; easing.type: Easing.OutCubic }
    }
    Rectangle {
        anchors.top: parent.top; width: parent.width; height: 80
        gradient: Gradient {
            GradientStop { position: 0; color: U.bg }
            GradientStop { position: 1; color: Qt.rgba(1, 1, 1, 0) }
        }
    }

    Column {
        id: column
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -20
        width: Math.min(parent.width - 96, 620)
        spacing: 0

        // The badge: a ring that closes, then a check (or a cross) that draws on.
        Item {
            id: badge
            width: 120; height: 120
            anchors.horizontalCenter: parent.horizontalCenter
            property real ring: 0
            property real mark: 0
            property real pop: 0.85
            scale: pop

            // Soft halo that blooms as the ring closes.
            Rectangle {
                anchors.centerIn: parent
                width: parent.width * (1 + badge.ring * 0.5)
                height: width
                radius: width / 2
                color: page.failed ? U.negative : U.positive
                opacity: 0.10 * badge.ring * (1.4 - badge.mark)
            }
            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: page.failed ? U.negativeSoft : U.positiveSoft
                opacity: badge.ring
            }
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: page.failed ? U.negative : U.positive
                    strokeWidth: 6
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    PathAngleArc {
                        centerX: 60; centerY: 60; radiusX: 56; radiusY: 56
                        startAngle: -90
                        sweepAngle: 360 * badge.ring
                    }
                }
                // Check: 5,12.5 → 10,17.5 → 19,7 on a 24 grid, ×5. Length ≈ 104 px = 11.6 strokes.
                ShapePath {
                    strokeColor: page.failed ? "transparent" : U.positive
                    strokeWidth: 9
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    joinStyle: ShapePath.RoundJoin
                    strokeStyle: ShapePath.DashLine
                    dashPattern: [12, 12]
                    dashOffset: 12 * (1 - badge.mark)
                    startX: 32; startY: 62
                    PathLine { x: 50; y: 80 }
                    PathLine { x: 88; y: 40 }
                }
            }
            // Failure: a cross instead.
            Shape {
                anchors.fill: parent
                visible: page.failed
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: U.negative
                    strokeWidth: 8
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    strokeStyle: ShapePath.DashLine
                    dashPattern: [7, 7]
                    dashOffset: 7 * (1 - badge.mark)
                    startX: 42; startY: 42
                    PathLine { x: 78; y: 78 }
                    PathMove { x: 78; y: 42 }
                    PathLine { x: 42; y: 78 }
                }
            }
        }

        Item { width: 1; height: 36 }

        Column {
            id: words
            width: parent.width
            spacing: 12
            opacity: 0
            transform: Translate { id: wordsShift; y: 14 }

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: page.failed ? qsTr("Cove couldn't finish installing") : qsTr("Cove is installed")
                color: U.ink
                font.family: U.font
                font.pixelSize: 40
                font.weight: Font.DemiBold
                font.letterSpacing: -1
                Accessible.role: Accessible.Heading
            }
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: page.failed
                      ? (config.failureMessage !== "" ? config.failureMessage
                         : qsTr("Something went wrong while setting up this computer."))
                      : qsTr("Restart to start using it. Remove the USB drive when the screen goes dark.")
                textFormat: Text.StyledText
                color: U.inkSoft
                font.family: U.font
                font.pixelSize: 17
                lineHeight: 1.3
            }
        }

        Item { width: 1; height: 28 }

        // What went wrong, for a bug report.
        Rectangle {
            visible: page.failed && config.failureDetails !== ""
            width: parent.width
            height: Math.min(180, details.implicitHeight + 28)
            radius: 16
            color: U.card
            border.width: 1
            border.color: U.line
            opacity: words.opacity
            Flickable {
                anchors.fill: parent
                anchors.margins: 14
                contentHeight: details.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ScrollBar { }
                TextEdit {
                    id: details
                    width: parent.width
                    readOnly: true
                    selectByMouse: true
                    wrapMode: TextEdit.Wrap
                    text: config.failureDetails
                    color: U.inkSoft
                    font.family: "monospace"
                    font.pixelSize: 12
                }
            }
        }

        Item { width: 1; height: page.failed && config.failureDetails !== "" ? 24 : 0 }

        Row {
            id: actions
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 12
            opacity: 0
            transform: Translate { id: actionsShift; y: 14 }

            CoveButton {
                kind: "secondary"
                text: page.failed ? qsTr("Close") : qsTr("Keep Exploring")
                onClicked: ViewManager.quit()
            }
            CoveButton {
                visible: !page.failed
                kind: "primary"
                text: qsTr("Restart Now")
                focus: true
                onClicked: config.doRestart(true)
            }
        }
    }

    SequentialAnimation {
        id: play
        ScriptAction { script: { wake.restart(); } }
        PauseAnimation { duration: 200 }
        ParallelAnimation {
            NumberAnimation { target: badge; property: "ring"; from: 0; to: 1; duration: 900; easing.type: Easing.InOutCubic }
            NumberAnimation { target: badge; property: "pop"; from: 0.85; to: 1; duration: 1100; easing.type: Easing.OutBack }
        }
        NumberAnimation { target: badge; property: "mark"; from: 0; to: 1; duration: 520; easing.type: Easing.OutCubic }
        ParallelAnimation {
            NumberAnimation { target: words; property: "opacity"; to: 1; duration: 700; easing.type: Easing.OutCubic }
            NumberAnimation { target: wordsShift; property: "y"; to: 0; duration: 800; easing.type: Easing.OutCubic }
            SequentialAnimation {
                PauseAnimation { duration: 220 }
                ParallelAnimation {
                    NumberAnimation { target: actions; property: "opacity"; to: 1; duration: 700; easing.type: Easing.OutCubic }
                    NumberAnimation { target: actionsShift; property: "y"; to: 0; duration: 800; easing.type: Easing.OutCubic }
                }
            }
        }
    }
}
