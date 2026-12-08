// Users: your name, picture and password, the other people on this computer, and KDE's page for
// adding and managing accounts.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Dialogs as Dialogs
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

SettingsPage {
    id: page
    title: qsTr("Users")
    subtitle: qsTr("Your account and the other people who use this computer.")
    iconName: "system-users-symbolic"
    tint: "Orange"
    sections: ({ password: passwordSection })

    Component.onCompleted: account.load()

    Connections {
        target: account
        function onFailed(message) { applicationWindow().showPassiveNotification(message) }
    }

    // A round picture, or the person's initials on an accent circle when they have none.
    component Avatar: Item {
        id: avatar
        property string source
        property string name
        property bool selected
        implicitWidth: Kirigami.Units.gridUnit * 3
        implicitHeight: implicitWidth
        Rectangle {
            anchors.fill: parent
            radius: width / 2
            visible: avatar.source.length === 0
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.lighter(Kirigami.Theme.highlightColor, 1.28) }
                GradientStop { position: 1; color: Kirigami.Theme.highlightColor }
            }
            QQC2.Label {
                anchors.centerIn: parent
                text: avatar.name.split(/\s+/).filter(w => w.length > 0).slice(0, 2).map(w => w[0].toUpperCase()).join("")
                color: "white"
                font.pixelSize: parent.height * 0.38
                font.weight: Font.DemiBold
            }
        }
        Kirigami.ShadowedImage {
            anchors.fill: parent
            visible: avatar.source.length > 0
            source: avatar.source
            radius: width / 2
            asynchronous: true
            fillMode: Image.PreserveAspectCrop
            sourceSize.width: width * 2
            sourceSize.height: height * 2
            border.width: avatar.selected ? 3 : 0
            border.color: Kirigami.Theme.highlightColor
        }
    }

    Section {
        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.gridUnit
            Avatar {
                implicitWidth: Kirigami.Units.gridUnit * 4.5
                source: account.picture
                name: account.realName || account.userName
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing
                QQC2.TextField {
                    id: nameField
                    Layout.fillWidth: true
                    Layout.maximumWidth: Kirigami.Units.gridUnit * 18
                    text: account.realName
                    placeholderText: qsTr("Your name")
                    font.pixelSize: Kirigami.Theme.defaultFont.pixelSize * 1.35
                    Accessible.name: qsTr("Your name")
                    onEditingFinished: account.setRealName(text)
                }
                QQC2.Label {
                    Layout.leftMargin: Kirigami.Units.smallSpacing
                    text: account.admin ? qsTr("%1 · Administrator").arg(account.userName) : account.userName
                    opacity: 0.6
                }
            }
        }
    }

    Section {
        heading: qsTr("Picture")
        description: qsTr("Shown on the sign-in and lock screens.")
        Flow {
            Layout.fillWidth: true
            spacing: Kirigami.Units.largeSpacing
            Repeater {
                model: account.stockPictures
                QQC2.AbstractButton {
                    id: stock
                    required property string modelData
                    width: Kirigami.Units.gridUnit * 3
                    height: width
                    hoverEnabled: true
                    text: modelData.split("/").pop().replace(/\.[a-z]+$/, "")
                    Accessible.name: text
                    QQC2.ToolTip.text: text
                    QQC2.ToolTip.visible: hovered
                    QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
                    onClicked: account.setPicture(modelData)
                    contentItem: Avatar {
                        source: stock.modelData
                        selected: account.picture.split("?")[0] === stock.modelData
                        scale: stock.pressed ? 0.94 : stock.hovered ? 1.05 : 1
                        Behavior on scale { NumberAnimation { duration: Kirigami.Units.shortDuration } }
                    }
                    background: null
                }
            }
        }
        QQC2.Button {
            text: qsTr("Choose a Picture…")
            icon.name: "document-open-symbolic"
            onClicked: fileDialog.open()
        }
    }

    Section {
        id: passwordSection
        heading: qsTr("Password")
        SettingRow {
            label: qsTr("Password")
            hint: qsTr("For signing in, unlocking the screen and confirming changes.")
            QQC2.Button {
                text: qsTr("Change…")
                onClicked: passwordSheet.open()
            }
        }
    }

    Section {
        heading: qsTr("Other people")
        description: account.others.length === 0 ? qsTr("Add an account for each person who uses this computer, so everyone has their own files and settings.") : ""
        Repeater {
            model: account.others
            ListItem {
                id: other
                required property var modelData
                text: modelData.realName || modelData.userName
                subtitle: modelData.admin ? qsTr("%1 · Administrator").arg(modelData.userName) : modelData.userName
                hoverEnabled: false
                Avatar {
                    Layout.preferredWidth: Kirigami.Units.gridUnit * 1.8
                    Layout.preferredHeight: Layout.preferredWidth
                    source: other.modelData.picture
                    name: other.text
                }
            }
        }
        ListItem {
            text: qsTr("Add or manage people")
            subtitle: qsTr("Opens the accounts window")
            iconName: "list-add-user-symbolic"
            onClicked: system.openPage("kcm_users")
            Kirigami.Icon {
                implicitWidth: Kirigami.Units.iconSizes.small
                implicitHeight: implicitWidth
                source: "go-next-symbolic"
                opacity: 0.6
            }
        }
    }

    DetailLink {
        text: qsTr("More account settings")
        page: "kcm_users"
    }

    Dialogs.FileDialog {
        id: fileDialog
        title: qsTr("Choose a Picture")
        nameFilters: [qsTr("Pictures (*.png *.jpg *.jpeg *.webp)")]
        onAccepted: account.setPicture(selectedFile.toString())
    }

    Sheet {
        id: passwordSheet
        width: Kirigami.Units.gridUnit * 22
        // "form", "busy", "done"
        property string stage: "form"
        property string error
        property bool wallet: false
        onOpened: {
            stage = "form";
            error = "";
            newPassword.text = "";
            repeatPassword.text = "";
            newPassword.forceActiveFocus();
        }
        readonly property bool valid: newPassword.text.length > 0 && newPassword.text === repeatPassword.text
        function submit() {
            if (!valid)
                return;
            stage = "busy";
            error = "";
            account.setPassword(newPassword.text);
        }
        Connections {
            target: account
            function onPasswordResult(ok, message) {
                if (ok) {
                    passwordSheet.wallet = account.hasWallet();
                    passwordSheet.stage = "done";
                } else {
                    passwordSheet.stage = "form";
                    passwordSheet.error = message;
                }
                newPassword.text = "";
                repeatPassword.text = "";
            }
        }

        contentItem: ColumnLayout {
            spacing: Kirigami.Units.largeSpacing
            Kirigami.Heading {
                text: passwordSheet.stage === "done" ? qsTr("Password changed") : qsTr("Change password")
                level: 3
            }
            ColumnLayout {
                visible: passwordSheet.stage !== "done"
                Layout.fillWidth: true
                spacing: Kirigami.Units.largeSpacing
                Kirigami.PasswordField {
                    id: newPassword
                    Layout.fillWidth: true
                    placeholderText: qsTr("New password")
                    enabled: passwordSheet.stage === "form"
                    onAccepted: repeatPassword.forceActiveFocus()
                    KeyNavigation.tab: repeatPassword
                }
                Kirigami.PasswordField {
                    id: repeatPassword
                    Layout.fillWidth: true
                    placeholderText: qsTr("Type it again")
                    enabled: passwordSheet.stage === "form"
                    onAccepted: passwordSheet.submit()
                }
                QQC2.Label {
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    font: Kirigami.Theme.smallFont
                    color: passwordSheet.error.length > 0 || mismatch ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
                    opacity: passwordSheet.error.length > 0 || mismatch ? 1 : 0.6
                    readonly property bool mismatch: repeatPassword.text.length > 0 && newPassword.text !== repeatPassword.text
                    text: passwordSheet.error.length > 0 ? passwordSheet.error
                        : mismatch ? qsTr("The two passwords don't match.")
                        : account.admin ? qsTr("You'll be asked to confirm with your current password.")
                        : qsTr("An administrator will be asked to confirm.")
                }
            }
            ColumnLayout {
                visible: passwordSheet.stage === "done"
                Layout.fillWidth: true
                spacing: Kirigami.Units.largeSpacing
                QQC2.Label {
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    text: passwordSheet.wallet
                        ? qsTr("Use the new password the next time you sign in. Your wallet of saved passwords still opens with the old one; change it too so it keeps opening by itself when you sign in.")
                        : qsTr("Use the new password the next time you sign in.")
                }
                QQC2.Button {
                    visible: passwordSheet.wallet
                    text: qsTr("Change Wallet Password…")
                    onClicked: {
                        account.changeWalletPassword();
                        passwordSheet.close();
                    }
                }
            }
            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: Kirigami.Units.smallSpacing
                QQC2.BusyIndicator {
                    visible: passwordSheet.stage === "busy"
                    running: visible
                    implicitWidth: Kirigami.Units.iconSizes.smallMedium
                    implicitHeight: implicitWidth
                }
                Item { Layout.fillWidth: true }
                QQC2.Button {
                    text: passwordSheet.stage === "done" ? qsTr("Done") : qsTr("Cancel")
                    enabled: passwordSheet.stage !== "busy"
                    onClicked: passwordSheet.close()
                }
                QQC2.Button {
                    visible: passwordSheet.stage !== "done"
                    text: qsTr("Change Password")
                    highlighted: true
                    enabled: passwordSheet.valid && passwordSheet.stage === "form"
                    onClicked: passwordSheet.submit()
                }
            }
        }
    }
}
