/* Installer · Welcome: language, a check that this computer can run Cove, and help links.
   `config` is Calamares' welcome Config (languagesModel, localeIndex, requirementsModel,
   unsatisfiedRequirements, supportUrl, knownIssuesUrl). */
import io.calamares.core 1.0
import io.calamares.ui 1.0

import QtQuick
import QtQuick.Shapes
import "CoveUi.js" as U

PageScaffold {
    id: page
    mark: true
    backdrop: true
    title: qsTr("Let's install Cove")
    subtitle: qsTr("It takes about ten minutes. Nothing on this computer changes until you confirm on the last screen, and you can go back at any step.")

    function onActivate() { enter(); }
    function onLeave() { }

    // Calamares reports progress as text only; treat the check as done once the messages
    // have been quiet for a moment (or after a few seconds at most).
    property bool checking: true
    Timer { id: settle; interval: 900; onTriggered: page.checking = false }
    Timer { interval: 8000; running: true; onTriggered: page.checking = false }
    Connections {
        target: config.requirementsModel
        function onProgressMessageChanged() { settle.restart(); }
        function onSatisfiedRequirementsChanged() { settle.restart(); }
    }
    Component.onCompleted: settle.restart()

    Column {
        width: parent.width
        spacing: 16

        CoveSelect {
            width: parent.width
            glyph: "globe"
            label: qsTr("Language")
            value: config.languagesModel.data(config.languagesModel.index(config.localeIndex, 0)) || ""
            model: config.languagesModel
            currentIndex: config.localeIndex
            onChosen: (i) => config.localeIndex = i
        }

        // This computer: checking → ready, or what is missing.
        Rectangle {
            width: parent.width
            height: reqColumn.implicitHeight + 36
            radius: U.radiusCard
            color: U.card
            border.width: 1
            border.color: U.line

            Column {
                id: reqColumn
                x: 18; y: 18
                width: parent.width - 36
                spacing: 14

                Row {
                    spacing: 14
                    Rectangle {
                        width: 38; height: 38; radius: 12
                        color: page.checking ? U.bg : config.requirementsModel.satisfiedMandatory
                               ? (unmet.count === 0 ? U.positiveSoft : U.warningSoft) : U.negativeSoft
                        CoveIcon {
                            anchors.centerIn: parent
                            visible: !page.checking
                            size: 20
                            kind: config.requirementsModel.satisfiedMandatory
                                  ? (unmet.count === 0 ? "check" : "warning") : "error"
                            color: config.requirementsModel.satisfiedMandatory
                                   ? (unmet.count === 0 ? U.positive : U.warning) : U.negative
                        }
                        // Spinner while checking: a three-quarter arc going round.
                        Shape {
                            anchors.centerIn: parent
                            width: 20; height: 20
                            visible: page.checking
                            preferredRendererType: Shape.CurveRenderer
                            ShapePath {
                                strokeColor: U.accent
                                strokeWidth: 2.2
                                fillColor: "transparent"
                                capStyle: ShapePath.RoundCap
                                PathAngleArc { centerX: 10; centerY: 10; radiusX: 8; radiusY: 8; startAngle: 0; sweepAngle: 270 }
                            }
                            RotationAnimation on rotation {
                                running: page.checking
                                from: 0; to: 360; duration: 900; loops: Animation.Infinite
                            }
                        }
                    }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2
                        Text {
                            text: page.checking ? qsTr("Checking this computer…")
                                : !config.requirementsModel.satisfiedMandatory ? qsTr("This computer can't run Cove yet")
                                : unmet.count === 0 ? qsTr("This computer is ready for Cove")
                                : qsTr("Ready, with a few notes")
                            color: U.ink
                            font.family: U.font
                            font.pixelSize: 16
                            font.weight: Font.DemiBold
                        }
                        Text {
                            visible: text !== ""
                            text: page.checking ? config.requirementsModel.progressMessage
                                : unmet.count === 0 ? qsTr("Enough space and memory, and everything else checks out.")
                                : ""
                            color: U.inkSoft
                            font.family: U.font
                            font.pixelSize: U.smallSize
                        }
                    }
                }

                Repeater {
                    id: unmet
                    model: config.unsatisfiedRequirements
                    Row {
                        required property string negatedText
                        required property bool mandatory
                        spacing: 10
                        width: reqColumn.width
                        CoveIcon {
                            kind: mandatory ? "error" : "info"
                            size: 18
                            color: mandatory ? U.negative : U.warning
                        }
                        Text {
                            width: parent.width - 28
                            wrapMode: Text.WordWrap
                            text: negatedText
                            color: U.ink
                            font.family: U.font
                            font.pixelSize: 14
                            lineHeight: 1.2
                        }
                    }
                }
            }
        }

        Row {
            spacing: 4
            CoveButton {
                kind: "quiet"
                visible: config.supportUrl !== ""
                text: qsTr("Get help")
                onClicked: Qt.openUrlExternally(config.supportUrl)
            }
            CoveButton {
                kind: "quiet"
                visible: config.knownIssuesUrl !== ""
                text: qsTr("Known issues")
                onClicked: Qt.openUrlExternally(config.knownIssuesUrl)
            }
        }
    }
}
