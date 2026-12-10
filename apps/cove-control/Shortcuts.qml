// The keyboard shortcut overlay (Meta+/): the screen dims and a card lists the shortcuts worth
// knowing. Esc, a click anywhere or Meta+/ again closes it.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import QtQuick.Window
import org.kde.kirigami as Kirigami
import "CoveTokens.js" as T

Window {
    id: root
    title: qsTr("Keyboard Shortcuts")
    flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint
    color: "transparent"
    visibility: Window.FullScreen
    visible: true

    function dismiss() { if (!fade.running) fade.start() }
    onActiveChanged: if (!active && shown) dismiss()
    property bool shown: false
    Component.onCompleted: { requestActivate(); appear.start(); shown = true; }

    // Card and backdrop come in together; going out they fade, then the app quits.
    NumberAnimation { id: appear; target: content; property: "opacity"; from: 0; to: 1; duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic }
    SequentialAnimation {
        id: fade
        NumberAnimation { target: content; property: "opacity"; to: 0; duration: Kirigami.Units.shortDuration }
        ScriptAction { script: Qt.quit() }
    }

    Item {
        id: content
        anchors.fill: parent
        opacity: 0
        focus: true
        Keys.onPressed: (event) => {
            if (event.key === Qt.Key_Escape || event.key === Qt.Key_Slash || event.key === Qt.Key_Question) {
                root.dismiss();
                event.accepted = true;
            }
        }

        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(0, 0, 0, 0.4)
        }
        MouseArea {
            anchors.fill: parent
            onClicked: root.dismiss()
        }

        Kirigami.ShadowedRectangle {
            id: card
            anchors.centerIn: parent
            width: Math.min(parent.width - Kirigami.Units.gridUnit * 4, columns.implicitWidth + padding * 2)
            height: Math.min(parent.height - Kirigami.Units.gridUnit * 4, body.implicitHeight + padding * 2)
            scale: 0.96 + 0.04 * content.opacity
            readonly property real padding: Kirigami.Units.gridUnit * 1.5
            Kirigami.Theme.colorSet: Kirigami.Theme.View
            Kirigami.Theme.inherit: false
            color: Qt.rgba(Kirigami.Theme.backgroundColor.r, Kirigami.Theme.backgroundColor.g, Kirigami.Theme.backgroundColor.b, 0.94)
            radius: T.radius.card
            border.width: 1
            border.color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.1)
            shadow.size: Kirigami.Units.gridUnit * 3
            shadow.yOffset: Kirigami.Units.smallSpacing * 2
            shadow.color: Qt.rgba(0, 0, 0, 0.35)

            // Clicks on the card don't close it.
            MouseArea { anchors.fill: parent }

            ColumnLayout {
                id: body
                anchors.fill: parent
                anchors.margins: card.padding
                spacing: Kirigami.Units.largeSpacing * 2

                RowLayout {
                    Layout.fillWidth: true
                    Kirigami.Heading {
                        level: 2
                        text: qsTr("Keyboard Shortcuts")
                        Layout.fillWidth: true
                    }
                    QQC2.Label {
                        text: qsTr("Change them in Settings › Keyboard")
                        opacity: 0.6
                        font: Kirigami.Theme.smallFont
                    }
                }

                GridLayout {
                    id: columns
                    Layout.fillWidth: true
                    columns: Math.max(1, Math.min(3, Math.floor((root.width - Kirigami.Units.gridUnit * 7) / (Kirigami.Units.gridUnit * 19))))
                    columnSpacing: Kirigami.Units.gridUnit * 2
                    rowSpacing: Kirigami.Units.largeSpacing * 2

                    Repeater {
                        model: shortcuts.groups
                        delegate: ColumnLayout {
                            required property var modelData
                            Layout.alignment: Qt.AlignTop
                            Layout.preferredWidth: Kirigami.Units.gridUnit * 17
                            spacing: Kirigami.Units.smallSpacing

                            QQC2.Label {
                                text: modelData.title
                                font.weight: Font.DemiBold
                                opacity: 0.7
                                Layout.bottomMargin: Kirigami.Units.smallSpacing
                            }
                            Repeater {
                                model: modelData.items
                                delegate: RowLayout {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    spacing: Kirigami.Units.largeSpacing
                                    QQC2.Label {
                                        text: modelData.label
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                    }
                                    Row {
                                        spacing: Kirigami.Units.smallSpacing / 2
                                        Repeater {
                                            model: modelData.keys
                                            delegate: Rectangle {
                                                required property string modelData
                                                width: Math.max(height, cap.implicitWidth + Kirigami.Units.smallSpacing * 3)
                                                height: cap.implicitHeight + Kirigami.Units.smallSpacing * 1.5
                                                radius: T.radius.control / 2
                                                color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.07)
                                                border.width: 1
                                                border.color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.14)
                                                QQC2.Label {
                                                    id: cap
                                                    anchors.centerIn: parent
                                                    text: parent.modelData
                                                    font: Kirigami.Theme.smallFont
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
