/* Cove login screen (SDDM, Qt 6). Always uses the dark palette: it sits on a dimmed,
   blurred wallpaper. Colours, fonts and timings are filled in from design/tokens.json.
   Context objects from SDDM: sddm, userModel, sessionModel, keyboard, config. */
import QtQuick
import QtQuick.Effects

Rectangle {
    id: root
    width: 1920
    height: 1080
    color: "@color.dark.background@"

    readonly property string uiFont: config.font || "@font.ui.family@"
    readonly property color text: "@color.dark.text@"
    readonly property color textSecondary: "@color.dark.textSecondary@"
    readonly property color accent: "@color.dark.accent@"
    readonly property color accentHover: "@color.dark.accentHover@"
    readonly property color negative: "@color.dark.negative@"
    readonly property int fast: @motion.fast@
    readonly property int normal: @motion.normal@

    property int userIndex: userModel.lastIndex >= 0 ? userModel.lastIndex : 0
    property int sessionIndex: sessionModel.lastIndex >= 0 ? sessionModel.lastIndex : 0
    property bool busy: false

    // ---- background
    Image {
        id: wallpaper
        anchors.fill: parent
        source: config.background ? "file://" + config.background : ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        visible: false
    }
    MultiEffect {
        anchors.fill: parent
        source: wallpaper
        blurEnabled: true
        blur: 0.9
        blurMax: 48
        brightness: -0.12
        visible: wallpaper.status === Image.Ready
    }
    Rectangle { anchors.fill: parent; color: "#000000"; opacity: 0.22 }

    // ---- clock
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: parent.height * 0.1
        spacing: 2
        Text {
            id: dateText
            anchors.horizontalCenter: parent.horizontalCenter
            color: root.text
            opacity: 0.9
            font.family: root.uiFont
            font.pointSize: 15
            font.weight: Font.Medium
        }
        Text {
            id: timeText
            anchors.horizontalCenter: parent.horizontalCenter
            color: root.text
            font.family: root.uiFont
            font.pointSize: 64
            font.weight: Font.Light
        }
        Timer {
            interval: 1000; running: true; repeat: true; triggeredOnStart: true
            onTriggered: {
                var now = new Date()
                timeText.text = Qt.formatTime(now, Qt.locale().timeFormat(Locale.ShortFormat))
                dateText.text = Qt.formatDate(now, "dddd d MMMM")
            }
        }
    }

    // ---- user + password
    Column {
        id: login
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: parent.height * 0.18
        spacing: 14

        ListView {
            id: users
            anchors.horizontalCenter: parent.horizontalCenter
            orientation: ListView.Horizontal
            interactive: false
            spacing: 22
            model: userModel
            currentIndex: root.userIndex
            width: Math.min(contentWidth, root.width - 80)
            height: 96
            delegate: Item {
                id: userDelegate
                required property int index
                required property string name
                required property string realName
                required property string icon
                readonly property bool current: ListView.isCurrentItem
                property string displayName: realName !== "" ? realName : name
                width: 96
                height: 96
                opacity: current ? 1 : 0.55
                scale: current ? 1 : 0.8
                Behavior on opacity { NumberAnimation { duration: root.normal } }
                Behavior on scale { NumberAnimation { duration: root.normal; easing.type: Easing.OutCubic } }

                Rectangle {
                    id: fallback
                    anchors.fill: parent
                    radius: width / 2
                    color: root.accent
                    visible: face.status !== Image.Ready
                    Text {
                        anchors.centerIn: parent
                        text: userDelegate.displayName.charAt(0).toUpperCase()
                        color: "@color.dark.onAccent@"
                        font.family: root.uiFont
                        font.pointSize: 30
                        font.weight: Font.Medium
                    }
                }
                Image {
                    id: face
                    anchors.fill: parent
                    source: userDelegate.icon !== "" ? "file://" + userDelegate.icon : ""
                    sourceSize: Qt.size(192, 192)
                    fillMode: Image.PreserveAspectCrop
                    visible: false
                }
                Rectangle {
                    id: faceMask
                    anchors.fill: parent
                    radius: width / 2
                    layer.enabled: true
                    visible: false
                }
                MultiEffect {
                    anchors.fill: parent
                    source: face
                    maskEnabled: true
                    maskSource: faceMask
                    visible: face.status === Image.Ready
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: { root.userIndex = userDelegate.index; password.forceActiveFocus() }
                }
                Accessible.role: Accessible.Button
                Accessible.name: displayName
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: users.currentItem ? users.currentItem.displayName : ""
            color: root.text
            font.family: root.uiFont
            font.pointSize: 14
            font.weight: Font.DemiBold
        }

        Item {
            id: field
            anchors.horizontalCenter: parent.horizontalCenter
            width: 260
            height: 36

            Rectangle {
                id: box
                anchors.fill: parent
                radius: height / 2
                color: "#FFFFFF"
                opacity: password.activeFocus ? 0.22 : 0.16
                Behavior on opacity { NumberAnimation { duration: root.fast } }
            }
            Rectangle {
                anchors.fill: parent
                radius: height / 2
                color: "transparent"
                border.width: password.activeFocus ? 2 : 1
                border.color: password.activeFocus ? root.accentHover : Qt.rgba(1, 1, 1, 0.25)
            }
            TextInput {
                id: password
                anchors.left: parent.left
                anchors.right: go.left
                anchors.leftMargin: 16
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                echoMode: TextInput.Password
                passwordCharacter: "•"
                color: root.text
                selectionColor: root.accent
                font.family: root.uiFont
                font.pointSize: 11
                clip: true
                focus: true
                enabled: !root.busy
                Accessible.role: Accessible.EditableText
                Accessible.name: qsTr("Password")
                Keys.onReturnPressed: root.submit()
                Keys.onEnterPressed: root.submit()
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: qsTr("Enter Password")
                    color: root.textSecondary
                    font: password.font
                    visible: password.text.length === 0 && !password.inputMethodComposing
                }
            }
            Rectangle {
                id: go
                anchors.right: parent.right
                anchors.rightMargin: 4
                anchors.verticalCenter: parent.verticalCenter
                width: 28
                height: 28
                radius: 14
                color: goArea.containsMouse ? root.accentHover : root.accent
                opacity: password.text.length > 0 ? 1 : 0.0
                Behavior on opacity { NumberAnimation { duration: root.fast } }
                Text {
                    anchors.centerIn: parent
                    text: "→"
                    color: "@color.dark.onAccent@"
                    font.family: root.uiFont
                    font.pointSize: 12
                    font.weight: Font.DemiBold
                }
                MouseArea { id: goArea; anchors.fill: parent; hoverEnabled: true; onClicked: root.submit() }
                Accessible.role: Accessible.Button
                Accessible.name: qsTr("Log In")
            }
            SequentialAnimation {
                id: shake
                loops: 2
                NumberAnimation { target: field; property: "anchors.horizontalCenterOffset"; to: -10; duration: 45 }
                NumberAnimation { target: field; property: "anchors.horizontalCenterOffset"; to: 10; duration: 90 }
                NumberAnimation { target: field; property: "anchors.horizontalCenterOffset"; to: 0; duration: 45 }
            }
        }

        Text {
            id: message
            anchors.horizontalCenter: parent.horizontalCenter
            color: root.textSecondary
            font.family: root.uiFont
            font.pointSize: 10
            text: keyboard.capsLock ? qsTr("Caps Lock is on") : " "
        }
    }

    // ---- bottom bar: session on the left, power on the right
    component BarButton: Rectangle {
        id: bb
        // Inline components cannot see the outer file's ids: values are filled in directly.
        property string uiFont: "@font.ui.family@"
        property string label
        signal activated()
        implicitWidth: lbl.implicitWidth + 28
        implicitHeight: 30
        radius: 15
        color: Qt.rgba(1, 1, 1, area.containsMouse || activeFocus ? 0.20 : 0.10)
        border.width: activeFocus ? 2 : 0
        border.color: "@color.dark.accentHover@"
        activeFocusOnTab: true
        Behavior on color { ColorAnimation { duration: @motion.fast@ } }
        Keys.onReturnPressed: activated()
        Keys.onSpacePressed: activated()
        Accessible.role: Accessible.Button
        Accessible.name: label
        Text {
            id: lbl
            anchors.centerIn: parent
            text: bb.label
            color: "@color.dark.text@"
            font.family: bb.uiFont
            font.pointSize: 10
        }
        MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onClicked: bb.activated() }
    }

    Row {
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.margins: 24
        spacing: 8
        BarButton {
            id: sessionButton
            visible: sessionModel.rowCount() > 1
            label: sessionName.text + "  ▾"
            onActivated: sessionMenu.visible = !sessionMenu.visible
        }
    }
    // Session names are only reachable through a delegate.
    Text { id: sessionName; visible: false }
    Rectangle {
        id: sessionMenu
        visible: false
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.leftMargin: 24
        anchors.bottomMargin: 64
        width: 260
        height: sessions.height + 12
        radius: @radius.card@
        color: "@color.dark.surface@"
        border.color: "@color.dark.border@"
        Column {
            id: sessions
            anchors.centerIn: parent
            width: parent.width - 12
            Repeater {
                model: sessionModel
                delegate: Rectangle {
                    required property int index
                    required property string name
                    width: sessions.width
                    height: 30
                    radius: @radius.control@
                    color: ma.containsMouse ? root.accent : "transparent"
                    Component.onCompleted: if (index === root.sessionIndex) sessionName.text = name
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        text: (index === root.sessionIndex ? "✓  " : "     ") + name
                        color: root.text
                        font.family: root.uiFont
                        font.pointSize: 10
                    }
                    MouseArea {
                        id: ma
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: {
                            root.sessionIndex = index
                            sessionName.text = name
                            sessionMenu.visible = false
                            password.forceActiveFocus()
                        }
                    }
                }
            }
        }
    }

    Row {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 24
        spacing: 8
        BarButton { label: qsTr("Sleep"); visible: sddm.canSuspend; onActivated: sddm.suspend() }
        BarButton { label: qsTr("Restart"); visible: sddm.canReboot; onActivated: sddm.reboot() }
        BarButton { label: qsTr("Shut Down"); visible: sddm.canPowerOff; onActivated: sddm.powerOff() }
    }

    function submit() {
        if (root.busy || !users.currentItem) return
        root.busy = true
        sddm.login(users.currentItem.name, password.text, root.sessionIndex)
    }

    Connections {
        target: sddm
        function onLoginFailed() {
            root.busy = false
            password.text = ""
            message.text = qsTr("Incorrect password. Try again.")
            message.color = root.negative
            shake.start()
            password.forceActiveFocus()
        }
        function onLoginSucceeded() {
            message.text = " "
        }
    }

    Keys.onEscapePressed: sessionMenu.visible = false
    Component.onCompleted: password.forceActiveFocus()
}
