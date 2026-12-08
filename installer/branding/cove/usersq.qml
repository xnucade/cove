/* Installer · Account: name, username, computer name and password, plus automatic login.
   `config` is Calamares' users Config (fullName, loginName, hostname with setters and *Status
   strings; setUserPassword / setUserPasswordSecondary with userPasswordValidity (0 valid,
   1 weak, 2 invalid) and userPasswordMessage; doAutoLogin / setAutoLogin). */
import io.calamares.core 1.0
import io.calamares.ui 1.0

import QtQuick
import QtQuick.Controls.Basic
import "CoveUi.js" as U

PageScaffold {
    id: page
    glyph: "user"
    compact: true
    title: qsTr("Create your account")
    subtitle: qsTr("You'll use this account every day. It can install apps and change settings.")

    function onActivate() { enter(); nameField.input.forceActiveFocus(); }
    function onLeave() { }

    function initials(name) {
        const words = String(name || "").trim().split(/\s+/).filter((w) => w !== "");
        if (words.length === 0) return "";
        const first = words[0].charAt(0);
        const last = words.length > 1 ? words[words.length - 1].charAt(0) : "";
        return (first + last).toUpperCase();
    }

    readonly property bool passwordTyped: password.text !== "" || confirm.text !== ""
    readonly property bool passwordsMatch: password.text === confirm.text

    Column {
        width: parent.width
        spacing: 18

        // Who: avatar + full name.
        Row {
            width: parent.width
            spacing: 18

            Rectangle {
                id: avatar
                width: 76; height: 76; radius: 38
                anchors.verticalCenter: parent.verticalCenter
                gradient: Gradient {
                    orientation: Gradient.Vertical
                    GradientStop { position: 0; color: Qt.lighter(U.accent, 1.35) }
                    GradientStop { position: 1; color: U.accent }
                }
                Text {
                    anchors.centerIn: parent
                    visible: text !== ""
                    text: page.initials(config.fullName)
                    color: "white"
                    font.family: U.font
                    font.pixelSize: 28
                    font.weight: Font.DemiBold
                }
                CoveIcon {
                    anchors.centerIn: parent
                    visible: config.fullName.trim() === ""
                    kind: "user"; size: 34; color: "white"; weight: 1.8
                }
            }

            CoveField {
                id: nameField
                width: parent.width - avatar.width - 18
                label: qsTr("Full name")
                placeholder: qsTr("Your name")
                text: config.fullName
                onEdited: (t) => config.setFullName(t)
            }
        }

        Row {
            width: parent.width
            spacing: 14
            CoveField {
                width: (parent.width - 14) / 2
                label: qsTr("Username")
                placeholder: qsTr("Used for your home folder")
                text: config.loginName
                message: text !== "" ? config.loginNameStatus : ""
                messageKind: message !== "" ? "error" : ""
                onEdited: (t) => config.setLoginName(t)
            }
            CoveField {
                width: (parent.width - 14) / 2
                label: qsTr("Computer name")
                placeholder: qsTr("How it appears on your network")
                text: config.hostname
                message: text !== "" ? config.hostnameStatus : ""
                messageKind: message !== "" ? "error" : ""
                onEdited: (t) => config.setHostName(t)
            }
        }

        Row {
            width: parent.width
            spacing: 14
            CoveField {
                id: password
                width: (parent.width - 14) / 2
                label: qsTr("Password")
                echoMode: TextInput.Password
                revealable: true
                text: config.userPassword
                onEdited: (t) => config.setUserPassword(t)
            }
            CoveField {
                id: confirm
                width: (parent.width - 14) / 2
                label: qsTr("Confirm password")
                echoMode: TextInput.Password
                revealable: true
                text: config.userPasswordSecondary
                onEdited: (t) => config.setUserPasswordSecondary(t)
            }
        }

        // One status line for both password fields.
        Row {
            spacing: 8
            visible: page.passwordTyped
            readonly property int validity: config.userPasswordValidity
            readonly property bool good: validity === 0
            CoveIcon {
                anchors.verticalCenter: parent.verticalCenter
                kind: parent.good ? "check" : parent.validity === 1 ? "info" : "error"
                size: 17
                weight: parent.good ? 2.2 : 1.8
                color: parent.good ? U.positive : parent.validity === 1 ? U.warning : U.negative
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: parent.good && config.userPasswordMessage === "" ? qsTr("Passwords match")
                      : config.userPasswordMessage
                color: parent.good ? U.positive : parent.validity === 1 ? U.warning : U.negative
                font.family: U.font
                font.pixelSize: U.smallSize
                font.weight: Font.Medium
            }
        }

        // Automatic login.
        Rectangle {
            width: parent.width
            height: 68
            radius: 16
            color: U.card
            border.width: 1
            border.color: U.line

            Rectangle {
                id: lockTile
                x: 14
                anchors.verticalCenter: parent.verticalCenter
                width: 40; height: 40; radius: 12
                color: U.accentSoft
                CoveIcon { anchors.centerIn: parent; kind: "lock"; size: 20; color: U.accent }
            }
            Column {
                anchors.left: lockTile.right
                anchors.leftMargin: 14
                anchors.right: toggle.left
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                Text {
                    text: qsTr("Log in automatically")
                    color: U.ink
                    font.family: U.font
                    font.pixelSize: 15
                    font.weight: Font.Medium
                }
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: qsTr("Skip the password at startup. Anyone with this computer can open your account.")
                    color: U.inkSoft
                    font.family: U.font
                    font.pixelSize: U.smallSize
                }
            }
            Switch {
                id: toggle
                anchors.right: parent.right
                anchors.rightMargin: 16
                anchors.verticalCenter: parent.verticalCenter
                checked: config.doAutoLogin
                onToggled: config.setAutoLogin(checked)
                Accessible.name: qsTr("Log in automatically")
                indicator: Rectangle {
                    implicitWidth: 50; implicitHeight: 30; radius: 15
                    color: toggle.checked ? U.accent : U.lineStrong
                    Behavior on color { ColorAnimation { duration: U.fast } }
                    border.width: toggle.visualFocus ? 2 : 0
                    border.color: Qt.darker(U.accent, 1.3)
                    Rectangle {
                        width: 24; height: 24; radius: 12
                        y: 3
                        x: toggle.checked ? parent.width - width - 3 : 3
                        Behavior on x { NumberAnimation { duration: U.normal; easing.type: Easing.OutBack } }
                        color: "white"
                        border.width: 0.5
                        border.color: Qt.rgba(0, 0, 0, 0.08)
                    }
                }
                contentItem: Item { }
            }
        }
    }
}
