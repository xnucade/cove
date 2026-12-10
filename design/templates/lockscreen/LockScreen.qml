/* Cove lock screen. Looks like the login screen (design/templates/sddm/Main.qml): at rest the time
   over the wallpaper; a key, click or mouse move wakes it, the wallpaper blurs, the time rises and
   a glass card comes up with the user and the password field.

   Installed over Plasma's own lockscreen/LockScreen.qml in the desktop shell package by
   cove-apply-lockscreen (a pacman hook re-applies it after Plasma upgrades), so it sits beside
   Plasma's MediaControls.qml, LockOsd.qml and PasswordSync. If this file ever fails to load, the
   greeter falls back to its built-in locker, so nobody is locked out.

   The unlocking logic follows Plasma's LockScreenUi.qml (SPDX: GPL-2.0-or-later, KDE authors):
   authenticators (password, fingerprint, smartcard), PAM prompts and messages, the PAM timeout,
   unlocking without a password, the password shared across screens, and only the active screen
   showing the card. Plasma's translations are reused for the strings it has.

   Colours, fonts, sizes and timings are filled in from design/tokens.json (login group; px at
   1080p, scaled to the screen).

   SPDX-License-Identifier: GPL-2.0-or-later */
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Shapes

import org.kde.kirigami as Kirigami
import org.kde.kscreenlocker as ScreenLocker
import org.kde.plasma.private.accessibility
import org.kde.plasma.private.keyboardindicator as KeyboardIndicator
import org.kde.plasma.private.sessions
import org.kde.plasma.workspace.components as PW
import org.kde.plasma.workspace.keyboardlayout as Keyboards
import org.kde.breeze.components as Breeze

Item {
    id: root

    // The greeter looks for these.
    property bool debug: false
    property string notification
    signal clearPassword()
    signal notificationRepeated()
    property bool viewVisible: false

    LayoutMirroring.enabled: Application.layoutDirection === Qt.RightToLeft
    LayoutMirroring.childrenInherit: true
    implicitWidth: 800
    implicitHeight: 600

    // Light text and icons for Plasma's own pieces (media controls, battery, on-screen display).
    Kirigami.Theme.inherit: false
    Kirigami.Theme.colorSet: Kirigami.Theme.Complementary

    readonly property string uiFont: "@font.ui.family@"
    readonly property color text: "@color.dark.text@"
    readonly property color textSecondary: "@color.dark.textSecondary@"
    readonly property color accent: "@color.dark.accent@"
    readonly property color accentHover: "@color.dark.accentHover@"
    readonly property color accentInk: "@color.dark.onAccent@"
    readonly property color negative: "@color.dark.negative@"
    readonly property int fast: @motion.fast@
    readonly property int normal: @motion.normal@
    readonly property int slow: @motion.slow@
    readonly property real u: Math.max(0.75, height / 1080)
    function px(v) { return Math.round(v * u) }
    function tr(context, s) { return i18ndc("plasma_shell_org.kde.plasma.desktop", context, s) }

    // ---- state
    // Awake = the card is showing. Plasma calls this uiVisible.
    property bool awake: false
    property bool seenMove: false
    // Set from the chosen authenticator (Component.onCompleted of its chip, as Plasma does).
    property bool expectingPrompt: false
    property bool showPrompt: false
    property bool passwordInput: true
    // Unlocked without being asked for anything: show an Unlock button instead of the field.
    property bool noPassword: false
    property string pendingPassword
    readonly property bool hold: password.text.length > 0 || noPassword || Keyboards.KWinVirtualKeyboard.visible

    function handleMessage(msg) {
        if (!msg)
            return
        if (!root.notification)
            root.notification += msg
        else if (root.notification.includes(msg))
            root.notificationRepeated()
        else
            root.notification += "\n" + msg
        root.awake = true
    }
    function startLogin() {
        const secret = password.text
        // Plasma moves focus off the field first: closing the app with a focused TextInput can crash (QTBUG-55460).
        go.forceActiveFocus()
        if (authenticator.pamTimeout) {
            root.pendingPassword = secret
            password.readOnly = true
        } else {
            authenticator.respond(secret)
        }
    }

    onAwakeChanged: {
        if (awake) {
            Window.window.requestActivate()
            password.forceActiveFocus()
        }
        if (hold)
            fadeout.stop()
        else if (awake)
            fadeout.restart()
        authenticator.startAuthenticating()
    }
    onHoldChanged: {
        if (hold) {
            fadeout.stop()
            awake = true
        } else {
            fadeout.restart()
        }
    }
    onNotificationRepeated: shake.start()

    Connections {
        target: authenticator
        function onFailed(kind) {
            if (kind != 0) // the non-interactive ones (fingerprint, smartcard) report on their own line
                return
            root.handleMessage(root.tr("@info:status", "Unlocking failed"))
            root.clearPassword()
            authenticator.startAuthenticating()
            notificationClear.restart()
            shake.start()
        }
        function onSucceeded() {
            // Stops pending authentication, so nothing times out behind us.
            authenticator.stopAuthenticating()
            if (!root.expectingPrompt)
                Qt.quit()
            if (authenticator.hadPrompt) {
                Qt.quit()
            } else {
                root.noPassword = true
                root.awake = true
                unlockButton.forceActiveFocus()
            }
        }
        function onInfoMessageChanged() { root.handleMessage(authenticator.infoMessage) }
        function onErrorMessageChanged() { root.handleMessage(authenticator.errorMessage) }
        function onPromptChanged() { root.handleMessage(authenticator.prompt) }
        function onPromptForSecretChanged() {
            reveal.on = false
            password.forceActiveFocus()
            if (root.showPrompt)
                root.handleMessage(authenticator.promptForSecret)
        }
        function onPamTimeoutChanged() {
            if (!authenticator.pamTimeout && root.pendingPassword.length > 0) {
                authenticator.respond(root.pendingPassword)
                root.pendingPassword = ""
                password.readOnly = false
            }
        }
    }

    SessionManagement { id: sessionManagement }
    Connections {
        target: sessionManagement
        function onAboutToSuspend() { root.clearPassword() }
    }
    AccessibilityStatus { id: accessibilityStatus }
    KeyboardIndicator.KeyState { id: capsLock; key: Qt.Key_CapsLock }

    // Keeps the backend listening while the card shows.
    Timer {
        interval: 1000
        repeat: true
        running: !authenticator.unlocked && root.awake
        onTriggered: authenticator.startAuthenticating()
    }
    // Back to rest when untouched.
    Timer {
        id: fadeout
        interval: @login.lockIdle@ * 1000
        onTriggered: {
            if (!root.hold) {
                reveal.on = false
                root.awake = false
            }
        }
    }
    Timer {
        id: notificationClear
        interval: 3000
        onTriggered: root.notification = ""
    }
    // Only the screen with the pointer or keyboard shows the card.
    ScreenLocker.ActiveScreenMonitor {
        lockscreenState: ScreenLocker.LockscreenState
        window: root.Window.window
        onActiveChanged: if (!active) root.awake = false
    }

    // ---- background: the wallpaper the greeter draws beneath us, blurred when awake
    MultiEffect {
        anchors.fill: parent
        source: typeof wallpaper !== "undefined" ? wallpaper : null
        autoPaddingEnabled: false
        blurEnabled: true
        blurMax: 64
        blur: root.awake ? @login.blur@ : 0
        brightness: root.awake ? -0.1 : -0.03
        visible: source !== null && GraphicsInfo.api !== GraphicsInfo.Software
        Behavior on blur { NumberAnimation { duration: root.slow; easing.type: Easing.OutCubic } }
        Behavior on brightness { NumberAnimation { duration: root.slow } }
    }
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.32) }
            GradientStop { position: 0.35; color: Qt.rgba(0, 0, 0, 0.08) }
            GradientStop { position: 0.75; color: Qt.rgba(0, 0, 0, 0.12) }
            GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.38) }
        }
    }
    Rectangle {
        anchors.fill: parent
        color: "#000000"
        opacity: root.awake ? 0.14 : 0
        Behavior on opacity { NumberAnimation { duration: root.slow } }
    }

    // ---- input: wakes on a press, a key or a real mouse move (the first move event is the
    // pointer appearing, not the user)
    MouseArea {
        id: input
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: root.awake ? Qt.ArrowCursor : Qt.BlankCursor
        onPressed: root.awake = true
        onPositionChanged: {
            if (root.seenMove)
                root.awake = true
            root.seenMove = true
        }
    }

    Item {
        id: content
        anchors.fill: parent
        opacity: 0
        Component.onCompleted: opacity = 1
        Behavior on opacity { NumberAnimation { duration: root.slow * 2 } }

        // ---- top right: battery (only on machines that have one)
        Breeze.Battery {
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: root.px(24)
            fontSize: Math.round(Kirigami.Theme.defaultFont.pointSize * 1.05)
        }

        // ---- time
        Column {
            id: clock
            anchors.horizontalCenter: parent.horizontalCenter
            y: root.awake ? root.height * 0.085 : root.height * 0.29
            scale: root.awake ? @login.clockAwakeScale@ : 1
            transformOrigin: Item.Top
            spacing: root.px(2)
            // A soft shadow so it reads on light wallpapers too.
            layer.enabled: GraphicsInfo.api !== GraphicsInfo.Software
            layer.effect: MultiEffect { shadowEnabled: true; shadowColor: "#000000"; shadowOpacity: 0.35; shadowBlur: 0.7; shadowVerticalOffset: 1 }
            opacity: root.awake ? 1 : (config.alwaysShowClock && !config.hideClockWhenIdle ? 1 : 0)
            Behavior on y { NumberAnimation { duration: root.slow; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: root.slow; easing.type: Easing.OutCubic } }
            Behavior on opacity { NumberAnimation { duration: root.slow } }

            Text {
                id: dateText
                anchors.horizontalCenter: parent.horizontalCenter
                color: root.text
                opacity: 0.9
                font.family: root.uiFont
                font.pixelSize: root.px(@login.dateSize@)
                font.weight: Font.Medium
            }
            Text {
                id: timeText
                anchors.horizontalCenter: parent.horizontalCenter
                color: root.text
                font.family: root.uiFont
                font.pixelSize: root.px(@login.clockSize@)
                font.weight: Font.Light
                lineHeight: 0.92
            }
            Timer {
                interval: 1000; running: true; repeat: true; triggeredOnStart: true
                onTriggered: {
                    const now = new Date()
                    let fmt = Qt.locale().timeFormat(Locale.ShortFormat).replace(/[:.]ss/, "")
                    if (/a/i.test(fmt))
                        fmt = fmt.replace(/hh/, "h")
                    timeText.text = Qt.formatTime(now, fmt)
                    dateText.text = Qt.formatDate(now, "dddd d MMMM")
                }
            }
        }

        // ---- the hint at rest
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: root.height * 0.2
            spacing: root.px(8)
            opacity: root.awake ? 0 : 0.85
            visible: opacity > 0
            // A soft shadow so it reads on light wallpapers too.
            layer.enabled: GraphicsInfo.api !== GraphicsInfo.Software
            layer.effect: MultiEffect { shadowEnabled: true; shadowColor: "#000000"; shadowOpacity: 0.35; shadowBlur: 0.7; shadowVerticalOffset: 1 }
            Behavior on opacity { NumberAnimation { duration: root.normal } }
            Glyph {
                anchors.verticalCenter: parent.verticalCenter
                size: root.px(16)
                d: "M6.5 11 H17.5 V20 H6.5 Z M8.8 11 V8 A3.2 3.2 0 0 1 15.2 8 V11"
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: i18n("Press a key or click to unlock")
                color: root.text
                font.family: root.uiFont
                font.pixelSize: root.px(15)
            }
        }

        // ---- the card. Stays visible (only see-through) at rest so the field keeps the focus and
        // the first keys typed land in it.
        Rectangle {
            id: card
            anchors.horizontalCenter: parent.horizontalCenter
            y: root.height * 0.53 - height / 2 + (root.awake ? 0 : root.px(28))
            width: root.px(@login.cardWidth@)
            height: cardColumn.implicitHeight + 2 * root.px(@login.cardPadding@)
            radius: root.px(@login.cardRadius@)
            color: Qt.rgba(1, 1, 1, @login.cardAlpha@)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.16)
            opacity: root.awake ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: root.normal } }
            Behavior on y { NumberAnimation { duration: root.slow; easing.type: Easing.OutCubic } }

            Column {
                id: cardColumn
                anchors.centerIn: parent
                width: parent.width - 2 * root.px(@login.cardPadding@)
                spacing: root.px(14)

                Avatar {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: root.px(@login.avatar@)
                    height: width
                    ring: Math.max(2, root.px(2))
                    source: kscreenlocker_userImage
                    letter: kscreenlocker_userName.charAt(0).toUpperCase()
                }
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: kscreenlocker_userName
                    color: root.text
                    font.family: root.uiFont
                    font.pixelSize: root.px(20)
                    font.weight: Font.DemiBold
                }

                // Password (or an Unlock button when nothing needs typing).
                Item {
                    id: field
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: root.px(@login.fieldWidth@)
                    height: root.px(@login.field@)
                    visible: root.passwordInput || root.noPassword

                    Rectangle {
                        anchors.fill: parent
                        visible: !root.noPassword
                        radius: height / 2
                        color: Qt.rgba(1, 1, 1, password.activeFocus ? 0.16 : 0.10)
                        border.width: password.activeFocus ? 2 : 1
                        border.color: password.activeFocus ? root.accentHover : Qt.rgba(1, 1, 1, 0.22)
                        Behavior on color { ColorAnimation { duration: root.fast } }
                    }
                    TextInput {
                        id: password
                        visible: !root.noPassword
                        anchors.left: parent.left
                        anchors.right: reveal.left
                        anchors.leftMargin: root.px(18)
                        anchors.rightMargin: root.px(6)
                        anchors.verticalCenter: parent.verticalCenter
                        echoMode: reveal.on ? TextInput.Normal : TextInput.Password
                        passwordCharacter: "•"
                        color: root.text
                        selectionColor: root.accent
                        selectedTextColor: root.accentInk
                        font.family: root.uiFont
                        font.pixelSize: root.px(15)
                        clip: true
                        focus: true
                        // Typing at rest wakes the screen; no blinking cursor while it can't be seen.
                        cursorVisible: root.awake && activeFocus
                        // Shared across screens (Plasma's PasswordSync singleton, beside this file).
                        text: PasswordSync.password
                        Accessible.role: Accessible.EditableText
                        Accessible.name: root.tr("@info:placeholder in text field", "Password")
                        Keys.onPressed: event => {
                            if (event.key === Qt.Key_Escape) {
                                // The greeter turns the screen off on Escape; go back to rest too.
                                if (root.awake) {
                                    root.awake = false
                                    if (Keyboards.KWinVirtualKeyboard.visible)
                                        Keyboards.KWinVirtualKeyboard.active = false
                                    root.clearPassword()
                                }
                                return
                            }
                            root.awake = true
                        }
                        Keys.onReturnPressed: if (root.awake) root.startLogin()
                        Keys.onEnterPressed: if (root.awake) root.startLogin()
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.tr("@info:placeholder in text field", "Password")
                            color: root.textSecondary
                            font: password.font
                            visible: password.text.length === 0 && !password.inputMethodComposing
                        }
                        Connections {
                            target: root
                            function onClearPassword() {
                                password.forceActiveFocus()
                                password.text = ""
                                password.text = Qt.binding(() => PasswordSync.password)
                            }
                        }
                    }
                    Binding {
                        target: PasswordSync
                        property: "password"
                        value: password.text
                    }
                    MouseArea {
                        id: reveal
                        property bool on: false
                        anchors.right: go.left
                        anchors.rightMargin: root.px(2)
                        anchors.verticalCenter: parent.verticalCenter
                        width: root.px(32)
                        height: width
                        hoverEnabled: true
                        visible: password.text.length > 0 && !root.noPassword
                        onClicked: { on = !on; password.forceActiveFocus() }
                        Accessible.role: Accessible.Button
                        Accessible.name: on ? i18n("Hide password") : i18n("Show password")
                        Glyph {
                            anchors.centerIn: parent
                            size: root.px(18)
                            opacity: reveal.containsMouse ? 1 : 0.7
                            d: reveal.on ? "M3 3 L21 21 M10.6 6 Q11.3 5.9 12 5.9 Q18 5.9 21.5 12 Q20.6 13.7 19.3 15 M15.2 17.4 Q13.7 18.1 12 18.1 Q6 18.1 2.5 12 Q3.7 9.8 5.4 8.4 M9.9 9.9 A3 3 0 0 0 14.1 14.1"
                                         : "M2.5 12 Q6 5.9 12 5.9 Q18 5.9 21.5 12 Q18 18.1 12 18.1 Q6 18.1 2.5 12 Z M15 12 A3 3 0 1 1 9 12 A3 3 0 1 1 15 12 Z"
                        }
                    }
                    Rectangle {
                        id: go
                        anchors.right: parent.right
                        anchors.rightMargin: root.px(5)
                        anchors.verticalCenter: parent.verticalCenter
                        visible: !root.noPassword
                        width: parent.height - 2 * root.px(5)
                        height: width
                        radius: width / 2
                        color: goArea.containsMouse || activeFocus ? root.accentHover : root.accent
                        opacity: password.text.length > 0 || password.readOnly ? 1 : 0.35
                        activeFocusOnTab: true
                        Behavior on opacity { NumberAnimation { duration: root.fast } }
                        Glyph {
                            anchors.centerIn: parent
                            size: root.px(18)
                            weight: 2.2
                            color: root.accentInk
                            visible: !password.readOnly
                            d: LayoutMirroring.enabled ? "M19 12 H5 M11 6 L5 12 L11 18" : "M5 12 H19 M13 6 L19 12 L13 18"
                        }
                        Glyph {
                            anchors.centerIn: parent
                            size: root.px(18)
                            weight: 2.2
                            color: root.accentInk
                            visible: password.readOnly
                            d: "M12 3 A9 9 0 0 1 21 12"
                            RotationAnimator on rotation { from: 0; to: 360; duration: 800; loops: Animation.Infinite; running: password.readOnly }
                        }
                        MouseArea { id: goArea; anchors.fill: parent; hoverEnabled: true; onClicked: root.startLogin() }
                        Keys.onReturnPressed: root.startLogin()
                        Keys.onEnterPressed: root.startLogin()
                        Accessible.role: Accessible.Button
                        Accessible.name: root.tr("@action:button accessible only", "Unlock")
                    }
                    // Unlocking without a password.
                    Rectangle {
                        id: unlockButton
                        anchors.fill: parent
                        visible: root.noPassword
                        radius: height / 2
                        color: unlockArea.containsMouse || activeFocus ? root.accentHover : root.accent
                        Text {
                            anchors.centerIn: parent
                            text: root.tr("@action:button no-password unlock", "Unlock")
                            color: root.accentInk
                            font.family: root.uiFont
                            font.pixelSize: root.px(15)
                            font.weight: Font.DemiBold
                        }
                        MouseArea { id: unlockArea; anchors.fill: parent; hoverEnabled: true; onClicked: Qt.quit() }
                        Keys.onReturnPressed: Qt.quit()
                        Keys.onEnterPressed: Qt.quit()
                        Keys.onSpacePressed: Qt.quit()
                        Accessible.role: Accessible.Button
                        Accessible.name: root.tr("@action:button no-password unlock", "Unlock")
                    }
                    SequentialAnimation {
                        id: shake
                        loops: 2
                        NumberAnimation { target: field; property: "anchors.horizontalCenterOffset"; to: -root.px(10); duration: 45 }
                        NumberAnimation { target: field; property: "anchors.horizontalCenterOffset"; to: root.px(10); duration: 90 }
                        NumberAnimation { target: field; property: "anchors.horizontalCenterOffset"; to: 0; duration: 45 }
                    }
                }

                // Fingerprint and smartcard, when set up: a hint, replaced by their errors.
                Hint {
                    width: parent.width
                    kind: ScreenLocker.Authenticator.Fingerprint
                    label: root.tr("@info:usagetip", "(or scan your fingerprint on the reader)")
                }
                Hint {
                    width: parent.width
                    kind: ScreenLocker.Authenticator.Smartcard
                    label: root.tr("@info:usagetip", "(or scan your smartcard)")
                }

                // The ways to unlock, when there is more than one (password, fingerprint, ...).
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: root.px(8)
                    visible: methods.count > 1
                    Repeater {
                        id: methods
                        model: ScreenLocker.AuthenticatorModel
                        delegate: Rectangle {
                            id: method
                            required property int type
                            required property string iconName
                            required property bool passwordField
                            required property bool expectingPrompt
                            required property string tooltip
                            required property bool showPrompt
                            required property bool functional
                            readonly property bool checked: authenticator.authenticator === type
                            function choose() {
                                authenticator.authenticator = type
                                root.notification = ""
                                root.passwordInput = passwordField
                                root.expectingPrompt = expectingPrompt
                                root.showPrompt = showPrompt
                            }
                            onFunctionalChanged: {
                                if (functional)
                                    return
                                root.notification = ""
                                root.passwordInput = false
                                root.handleMessage(root.tr("@info:status", "This authentication method is not functioning correctly. Please try another method, and check your system configuration."))
                            }
                            Component.onCompleted: if (checked) choose()
                            width: root.px(36)
                            height: width
                            radius: width / 2
                            color: Qt.rgba(1, 1, 1, checked ? 0.24 : methodArea.containsMouse ? 0.16 : 0.08)
                            border.width: checked ? 1 : 0
                            border.color: Qt.rgba(1, 1, 1, 0.3)
                            opacity: functional ? 1 : 0.5
                            Kirigami.Icon {
                                anchors.centerIn: parent
                                width: root.px(18)
                                height: width
                                source: method.iconName
                                color: method.functional ? root.text : root.negative
                                isMask: true
                            }
                            MouseArea {
                                id: methodArea
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: method.functional
                                onClicked: method.choose()
                            }
                            Accessible.role: Accessible.Button
                            Accessible.name: tooltip
                        }
                    }
                }
            }
            // At rest a click here only wakes the screen.
            MouseArea {
                anchors.fill: parent
                visible: !root.awake
                onPressed: root.awake = true
            }
        }

        // Caps Lock, Slow Keys and messages from the system, just under the card, on a dark pill so
        // they read on any wallpaper.
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: card.bottom
            anchors.topMargin: root.px(12)
            width: message.width + root.px(28)
            height: message.height + root.px(12)
            radius: Math.min(height / 2, root.px(16))
            color: Qt.rgba(0, 0, 0, 0.42)
            opacity: root.awake && message.text !== "" ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: root.fast } }
            Text {
                id: message
                anchors.centerIn: parent
                width: Math.min(implicitWidth, Math.min(root.width - root.px(80), root.px(520)))
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
                text: {
                    const parts = []
                    if (capsLock.locked)
                        parts.push(root.tr("@info:status", "Caps Lock is on"))
                    if (accessibilityStatus.slowKeysEnabled)
                        parts.push(root.tr("@info:status", "Slow Keys are enabled"))
                    if (root.notification)
                        parts.push(root.notification)
                    return parts.join("  ·  ")
                }
                // Messages from the system in a warm red; Caps Lock and Slow Keys in plain text.
                color: root.notification !== "" ? Qt.lighter(root.negative, 1.25) : root.text
                font.family: root.uiFont
                font.pixelSize: root.px(13)
            }
        }

        // Now playing, under the card (Plasma's media controls, in a glass strip).
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: card.bottom
            anchors.topMargin: root.px(56)
            width: root.px(@login.cardWidth@)
            height: media.item ? media.item.implicitHeight + root.px(20) : 0
            radius: root.px(18)
            color: Qt.rgba(1, 1, 1, 0.08)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.12)
            visible: media.item !== null && media.item.visible
            opacity: root.awake ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: root.normal } }
            Loader {
                id: media
                anchors.fill: parent
                anchors.margins: root.px(10)
                active: config.showMediaControls
                source: "MediaControls.qml"
            }
        }

        // Volume and brightness changes while locked.
        Loader {
            z: 2
            active: root.viewVisible
            source: "LockOsd.qml"
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: root.px(24)
        }

        // ---- bottom left: on-screen keyboard and keyboard layout
        Row {
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            anchors.margins: root.px(24)
            spacing: root.px(10)
            opacity: root.awake ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: root.normal } }
            RoundButton {
                size: root.px(@login.barButton@)
                font: root.uiFont
                label: root.tr("Button to show/hide virtual keyboard", "Virtual Keyboard")
                visible: Keyboards.KWinVirtualKeyboard.available
                d: "M3.5 7 H20.5 V17 H3.5 Z M7 10.5 H7.1 M10.3 10.5 H10.4 M13.6 10.5 H13.7 M17 10.5 H17.1 M8 14 H16"
                onActivated: {
                    if (Keyboards.KWinVirtualKeyboard.visible) {
                        Keyboards.KWinVirtualKeyboard.active = false
                    } else {
                        // The field must keep the focus or the on-screen keys go nowhere.
                        password.forceActiveFocus()
                        Keyboards.KWinVirtualKeyboard.forceActivate()
                    }
                }
            }
            Rectangle {
                id: layoutPill
                visible: layoutSwitcher.hasMultipleKeyboardLayouts
                height: root.px(@login.barButton@)
                width: layoutLabel.implicitWidth + root.px(32)
                radius: height / 2
                color: Qt.rgba(1, 1, 1, layoutSwitcher.containsMouse || activeFocus ? 0.2 : 0.1)
                border.width: activeFocus ? 2 : 1
                border.color: activeFocus ? root.accentHover : Qt.rgba(1, 1, 1, 0.14)
                activeFocusOnTab: true
                Keys.onReturnPressed: layoutSwitcher.keyboardLayout.switchToNextLayout()
                Keys.onSpacePressed: layoutSwitcher.keyboardLayout.switchToNextLayout()
                Accessible.role: Accessible.Button
                Accessible.name: layoutSwitcher.layoutNames.longName
                Accessible.description: root.tr("Button to change keyboard layout", "Switch layout")
                Text {
                    id: layoutLabel
                    anchors.centerIn: parent
                    text: (layoutSwitcher.layoutNames.shortName || "").toUpperCase()
                    color: root.text
                    font.family: root.uiFont
                    font.pixelSize: root.px(14)
                }
                PW.KeyboardLayoutSwitcher {
                    id: layoutSwitcher
                    anchors.fill: parent
                    hoverEnabled: true
                    // Clicks and the wheel switch layouts.
                }
            }
        }

        // ---- bottom right: sleep, hibernate, switch user
        Row {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: root.px(24)
            spacing: root.px(10)
            opacity: root.awake ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: root.normal } }
            RoundButton {
                size: root.px(@login.barButton@)
                font: root.uiFont
                label: i18n("Sleep")
                visible: sessionManagement.canSuspend
                d: "M19.5 14.6 A8 8 0 1 1 9.4 4.5 A6.6 6.6 0 0 0 19.5 14.6 Z"
                onActivated: sessionManagement.suspend()
            }
            RoundButton {
                size: root.px(@login.barButton@)
                font: root.uiFont
                label: i18n("Hibernate")
                visible: sessionManagement.canHibernate
                d: "M12 3.5 V20.5 M4.6 7.75 L19.4 16.25 M4.6 16.25 L19.4 7.75 M9.8 4.6 L12 6.5 L14.2 4.6 M9.8 19.4 L12 17.5 L14.2 19.4"
                onActivated: sessionManagement.hibernate()
            }
            RoundButton {
                size: root.px(@login.barButton@)
                font: root.uiFont
                label: i18n("Switch User")
                visible: sessionManagement.canSwitchUser
                d: "M9.5 11.5 A3.5 3.5 0 1 0 9.5 4.5 A3.5 3.5 0 1 0 9.5 11.5 Z M3.5 19.5 Q3.5 14 9.5 14 Q15.5 14 15.5 19.5 M16.5 5 A3 3 0 0 1 16.5 11 M18 14.3 Q20.5 15.3 20.5 19.5"
                onActivated: sessionManagement.switchUser()
            }
        }
    }

    // ---- pieces (the same as the login screen's)

    // A stroked 24-unit icon.
    component Glyph: Shape {
        id: g
        property string d
        property color color: "@color.dark.text@"
        property real size: 20
        property real weight: 1.8
        width: size
        height: size
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: g.color
            strokeWidth: g.weight * g.size / 20
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            scale: Qt.size(g.size / 24, g.size / 24)
            PathSvg { path: g.d }
        }
    }

    // A round picture, or the first letter on the accent.
    component Avatar: Item {
        id: av
        property string source
        property string letter
        property real ring: 0
        Rectangle {
            anchors.fill: parent
            anchors.margins: -av.ring * 2
            radius: width / 2
            color: "transparent"
            border.width: av.ring
            border.color: Qt.rgba(1, 1, 1, 0.3)
            visible: av.ring > 0
        }
        Rectangle {
            anchors.fill: parent
            radius: width / 2
            gradient: Gradient {
                GradientStop { position: 0; color: "@color.dark.accentHover@" }
                GradientStop { position: 1; color: "@color.dark.accent@" }
            }
            visible: face.status !== Image.Ready
            Text {
                anchors.centerIn: parent
                text: av.letter
                color: "@color.dark.onAccent@"
                font.family: "@font.ui.family@"
                font.pixelSize: Math.round(av.width * 0.42)
                font.weight: Font.Medium
            }
        }
        Image {
            id: face
            anchors.fill: parent
            source: av.source !== "" ? "file://" + av.source.split("/").map(encodeURIComponent).join("/") : ""
            sourceSize: Qt.size(256, 256)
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
    }

    // A round glass button with an icon; its name shows above it on hover or focus.
    component RoundButton: Rectangle {
        id: rb
        property string font
        property real size: 44
        property string label
        property string d
        signal activated()
        width: size
        height: size
        radius: size / 2
        color: Qt.rgba(1, 1, 1, area.pressed ? 0.26 : area.containsMouse || activeFocus ? 0.2 : 0.1)
        border.width: activeFocus ? 2 : 1
        border.color: activeFocus ? "@color.dark.accentHover@" : Qt.rgba(1, 1, 1, 0.14)
        activeFocusOnTab: true
        Behavior on color { ColorAnimation { duration: @motion.fast@ } }
        Keys.onReturnPressed: activated()
        Keys.onSpacePressed: activated()
        Accessible.role: Accessible.Button
        Accessible.name: label
        Glyph {
            anchors.centerIn: parent
            size: Math.round(rb.size * 0.45)
            d: rb.d
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.top
            anchors.bottomMargin: Math.round(rb.size * 0.2)
            text: rb.label
            color: "@color.dark.text@"
            font.family: rb.font
            font.pixelSize: Math.round(rb.size * 0.3)
            opacity: area.containsMouse || rb.activeFocus ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: @motion.fast@ } }
        }
        MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onClicked: rb.activated() }
    }

    // A fingerprint or smartcard hint: shown when that method is set up, swapped for its error
    // for a moment when it fails.
    component Hint: Text {
        id: hint
        required property int kind
        required property string label
        visible: authenticator.authenticatorTypes & kind
        text: label
        textFormat: Text.PlainText
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        color: "@color.dark.textSecondary@"
        font.family: "@font.ui.family@"
        font.pixelSize: 13
        Connections {
            target: authenticator
            function onNoninteractiveError(kind, auth) {
                if (kind & hint.kind) {
                    hint.text = Qt.binding(() => auth.errorMessage)
                    hint.color = "@color.dark.negative@"
                    restore.restart()
                }
            }
        }
        Timer {
            id: restore
            interval: 5000
            onTriggered: {
                hint.text = Qt.binding(() => hint.label)
                hint.color = "@color.dark.textSecondary@"
            }
        }
    }
}
