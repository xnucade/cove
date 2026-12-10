/* Labelled text field with a status line under it.
   messageKind: "error", "ok" or "" (neutral hint). */
import QtQuick
import QtQuick.Controls.Basic
import "CoveUi.js" as U

Column {
    id: f

    property string label
    property alias text: input.text
    property alias placeholder: input.placeholderText
    property alias echoMode: input.echoMode
    property alias validator: input.validator
    property alias acceptableInput: input.acceptableInput
    property alias input: input
    property string message
    property string messageKind: ""
    property bool revealable: false
    signal edited(string text)

    spacing: 8

    Text {
        text: f.label
        visible: text !== ""
        color: U.ink
        font.family: U.font
        font.pixelSize: U.labelSize
        font.weight: Font.Medium
    }

    TextField {
        id: input
        width: parent.width
        implicitHeight: U.controlHeight + 2
        leftPadding: 16
        rightPadding: f.revealable ? 48 : 16
        font.family: U.font
        font.pixelSize: 16
        color: U.ink
        placeholderTextColor: U.inkFaint
        selectionColor: U.accent
        selectedTextColor: U.onAccent
        inputMethodHints: echoMode === TextInput.Password ? Qt.ImhNoAutoUppercase | Qt.ImhSensitiveData : Qt.ImhNone
        onTextEdited: f.edited(text)

        background: Rectangle {
            radius: U.radiusControl
            color: U.card
            border.width: input.activeFocus ? 2 : 1
            border.color: input.activeFocus ? U.accent
                        : f.messageKind === "error" && input.text !== "" ? U.negative
                        : input.hovered ? U.lineStrong : U.line
            Behavior on border.color { ColorAnimation { duration: U.fast } }
            // Soft focus halo.
            Rectangle {
                anchors.fill: parent
                anchors.margins: -4
                radius: U.radiusControl + 4
                color: "transparent"
                border.width: 4
                border.color: U.accentSoft
                visible: input.activeFocus
                z: -1
            }
        }

        // Show / hide for password fields.
        Rectangle {
            visible: f.revealable
            anchors.right: parent.right
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            width: 34; height: 34; radius: 10
            color: eyeArea.containsMouse ? U.bg : "transparent"
            CoveIcon { anchors.centerIn: parent; kind: input.echoMode === TextInput.Normal ? "eye-off" : "eye"; color: U.inkSoft }
            MouseArea {
                id: eyeArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: input.echoMode = input.echoMode === TextInput.Normal ? TextInput.Password : TextInput.Normal
            }
            Accessible.role: Accessible.Button
            Accessible.name: input.echoMode === TextInput.Normal ? qsTr("Hide password") : qsTr("Show password")
        }
    }

    Item {
        width: parent.width
        height: msg.text !== "" ? msg.implicitHeight : 0
        Behavior on height { NumberAnimation { duration: U.normal; easing.type: Easing.OutCubic } }
        clip: true
        Text {
            id: msg
            width: parent.width
            text: f.message
            wrapMode: Text.WordWrap
            color: f.messageKind === "error" ? U.negative : f.messageKind === "ok" ? U.positive : U.inkSoft
            font.family: U.font
            font.pixelSize: U.smallSize
        }
    }
}
