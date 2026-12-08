/* Cove login screen (SDDM, Qt 6). Always uses the dark palette over the wallpaper.
   Two states. At rest: the time, large, over a lightly dimmed wallpaper, and a hint. Awake (any
   key, click or scroll): the wallpaper blurs, the time rises and shrinks, and a glass card comes
   up with the user, the password field and, when there is more than one, the other users below.
   Typing at rest goes straight into the password. Left alone with an empty field it rests again.
   Corners: the Cove mark and computer name (top left), session and keyboard layout (bottom left),
   power (bottom right).
   Colours, fonts, sizes and timings are filled in from design/tokens.json (the login group sizes
   are px at 1080p, scaled to the screen). Context objects from SDDM: sddm, userModel,
   sessionModel, keyboard, config. */
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes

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
    readonly property color accentInk: "@color.dark.onAccent@"
    readonly property color negative: "@color.dark.negative@"
    readonly property int fast: @motion.fast@
    readonly property int normal: @motion.normal@
    readonly property int slow: @motion.slow@
    // One unit = 1px at 1080p.
    readonly property real u: Math.max(0.75, height / 1080)
    function px(v) { return Math.round(v * u) }

    property int userIndex: userModel.lastIndex >= 0 ? userModel.lastIndex : 0
    property int sessionIndex: sessionModel.lastIndex >= 0 ? sessionModel.lastIndex : 0
    property bool busy: false
    property bool awake: false
    property bool failed: false

    function wake() {
        awake = true
        idle.restart()
        if (!sessionMenu.visible)
            password.forceActiveFocus()
    }
    function rest() {
        if (busy || password.text.length > 0 || sessionMenu.visible)
            return
        awake = false
        failed = false
    }

    // Quiet again after a while untouched.
    Timer {
        id: idle
        interval: @login.idle@ * 1000
        onTriggered: root.rest()
    }

    // ---- background: sharp at rest, blurred and a little darker when awake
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
        blurMax: 64
        blur: root.awake ? @login.blur@ : 0
        brightness: root.awake ? -0.1 : -0.03
        visible: wallpaper.status === Image.Ready
        Behavior on blur { NumberAnimation { duration: root.slow; easing.type: Easing.OutCubic } }
        Behavior on brightness { NumberAnimation { duration: root.slow } }
    }
    // Shade at the top and bottom so the time and the corner controls read on any wallpaper.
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

    // Clicks and scrolls anywhere wake it (or close the session menu).
    MouseArea {
        anchors.fill: parent
        onPressed: { sessionMenu.visible = false; root.wake() }
        onWheel: root.wake()
    }

    // ---- everything else fades out together once the session starts
    Item {
        id: content
        anchors.fill: parent
        Behavior on opacity { NumberAnimation { duration: root.normal } }

        // ---- top left: the mark and this computer's name
        Row {
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.margins: root.px(28)
            spacing: root.px(10)
            Image {
                anchors.verticalCenter: parent.verticalCenter
                source: "logo.png"
                width: root.px(26)
                height: width
                sourceSize: Qt.size(128, 128)
                smooth: true
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: sddm.hostName
                color: root.text
                opacity: 0.85
                font.family: root.uiFont
                font.pixelSize: root.px(15)
                font.weight: Font.Medium
            }
        }

        // ---- time
        Column {
            id: clock
            anchors.horizontalCenter: parent.horizontalCenter
            y: root.awake ? root.height * 0.085 : root.height * 0.29
            scale: root.awake ? @login.clockAwakeScale@ : 1
            transformOrigin: Item.Top
            spacing: root.px(2)
            Behavior on y { NumberAnimation { duration: root.slow; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: root.slow; easing.type: Easing.OutCubic } }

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
                // Tighter than the font's own line height: the digits have no descenders.
                lineHeight: 0.92
            }
            Timer {
                interval: 1000; running: true; repeat: true; triggeredOnStart: true
                onTriggered: {
                    const now = new Date()
                    // The region's short format, without seconds and without a leading zero on 12-hour time.
                    let fmt = Qt.locale().timeFormat(Locale.ShortFormat).replace(/[:.]ss/, "")
                    if (/a/i.test(fmt))
                        fmt = fmt.replace(/hh/, "h")
                    timeText.text = Qt.formatTime(now, fmt)
                    dateText.text = Qt.formatDate(now, "dddd d MMMM")
                }
            }
        }

        // ---- the hint at rest
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: root.height * 0.2
            text: qsTr("Press a key or click to log in")
            color: root.text
            font.family: root.uiFont
            font.pixelSize: root.px(15)
            opacity: root.awake ? 0 : 0.75
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: root.normal } }
        }

        // ---- the card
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
            // Stays visible (only see-through) at rest: the password field keeps the keyboard focus
            // so the first keys typed land in it.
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
                    source: users.currentItem ? users.currentItem.icon : ""
                    letter: users.currentItem ? users.currentItem.displayName.charAt(0).toUpperCase() : ""
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: users.currentItem ? users.currentItem.displayName : ""
                    color: root.text
                    font.family: root.uiFont
                    font.pixelSize: root.px(20)
                    font.weight: Font.DemiBold
                }

                Item {
                    id: field
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: root.px(@login.fieldWidth@)
                    height: root.px(@login.field@)

                    Rectangle {
                        anchors.fill: parent
                        radius: height / 2
                        color: Qt.rgba(1, 1, 1, password.activeFocus ? 0.16 : 0.10)
                        border.width: password.activeFocus || root.failed ? 2 : 1
                        border.color: root.failed ? root.negative
                                                  : password.activeFocus ? root.accentHover : Qt.rgba(1, 1, 1, 0.22)
                        Behavior on color { ColorAnimation { duration: root.fast } }
                    }
                    TextInput {
                        id: password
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
                        readOnly: root.busy
                        Accessible.role: Accessible.EditableText
                        Accessible.name: qsTr("Password")
                        // Any key wakes the screen; printable ones still land in the field.
                        Keys.onPressed: event => {
                            if (event.key === Qt.Key_Escape) {
                                if (sessionMenu.visible) sessionMenu.visible = false
                                else if (password.text.length > 0) password.text = ""
                                else root.rest()
                                event.accepted = true
                                return
                            }
                            root.failed = false
                            root.wake()
                        }
                        Keys.onReturnPressed: root.submit()
                        Keys.onEnterPressed: root.submit()
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: qsTr("Password")
                            color: root.textSecondary
                            font: password.font
                            visible: password.text.length === 0 && !password.inputMethodComposing
                        }
                    }
                    // Show or hide what was typed.
                    MouseArea {
                        id: reveal
                        property bool on: false
                        anchors.right: go.left
                        anchors.rightMargin: root.px(2)
                        anchors.verticalCenter: parent.verticalCenter
                        width: root.px(32)
                        height: width
                        hoverEnabled: true
                        visible: password.text.length > 0
                        onClicked: { on = !on; password.forceActiveFocus() }
                        Accessible.role: Accessible.Button
                        Accessible.name: on ? qsTr("Hide password") : qsTr("Show password")
                        Glyph {
                            anchors.centerIn: parent
                            size: root.px(18)
                            color: root.text
                            opacity: reveal.containsMouse ? 1 : 0.7
                            d: reveal.on ? "M3 3 L21 21 M10.6 6 Q11.3 5.9 12 5.9 Q18 5.9 21.5 12 Q20.6 13.7 19.3 15 M15.2 17.4 Q13.7 18.1 12 18.1 Q6 18.1 2.5 12 Q3.7 9.8 5.4 8.4 M9.9 9.9 A3 3 0 0 0 14.1 14.1"
                                         : "M2.5 12 Q6 5.9 12 5.9 Q18 5.9 21.5 12 Q18 18.1 12 18.1 Q6 18.1 2.5 12 Z M15 12 A3 3 0 1 1 9 12 A3 3 0 1 1 15 12 Z"
                        }
                    }
                    // Log in; a spinner while the session starts.
                    Rectangle {
                        id: go
                        anchors.right: parent.right
                        anchors.rightMargin: root.px(5)
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.height - 2 * root.px(5)
                        height: width
                        radius: width / 2
                        color: goArea.containsMouse ? root.accentHover : root.accent
                        opacity: password.text.length > 0 || root.busy ? 1 : 0.35
                        Behavior on opacity { NumberAnimation { duration: root.fast } }
                        Behavior on color { ColorAnimation { duration: root.fast } }
                        Glyph {
                            anchors.centerIn: parent
                            size: root.px(18)
                            weight: 2.2
                            color: root.accentInk
                            visible: !root.busy
                            d: "M5 12 H19 M13 6 L19 12 L13 18"
                        }
                        Glyph {
                            anchors.centerIn: parent
                            size: root.px(18)
                            weight: 2.2
                            color: root.accentInk
                            visible: root.busy
                            d: "M12 3 A9 9 0 0 1 21 12"
                            RotationAnimator on rotation { from: 0; to: 360; duration: 800; loops: Animation.Infinite; running: root.busy }
                        }
                        MouseArea { id: goArea; anchors.fill: parent; hoverEnabled: true; onClicked: root.submit() }
                        Accessible.role: Accessible.Button
                        Accessible.name: qsTr("Log In")
                    }
                    SequentialAnimation {
                        id: shake
                        loops: 2
                        NumberAnimation { target: field; property: "anchors.horizontalCenterOffset"; to: -root.px(10); duration: 45 }
                        NumberAnimation { target: field; property: "anchors.horizontalCenterOffset"; to: root.px(10); duration: 90 }
                        NumberAnimation { target: field; property: "anchors.horizontalCenterOffset"; to: 0; duration: 45 }
                    }
                }
            }
            // At rest a click here only wakes the screen.
            MouseArea {
                anchors.fill: parent
                visible: !root.awake
                onPressed: root.wake()
            }
        }

        // Caps Lock, or why the last try failed, just under the card.
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: card.bottom
            anchors.topMargin: root.px(14)
            height: root.px(20)
            spacing: root.px(6)
            readonly property bool caps: keyboard.capsLock
            opacity: root.awake && (root.failed || caps) ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: root.fast } }
            Glyph {
                anchors.verticalCenter: parent.verticalCenter
                visible: !root.failed
                size: root.px(15)
                color: root.text
                d: "M12 4 L4.5 11.5 H8.5 V15 H15.5 V11.5 H19.5 Z M8.5 19 H15.5"
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.failed ? qsTr("Incorrect password. Try again.") : qsTr("Caps Lock is on")
                color: root.failed ? root.negative : root.text
                font.family: root.uiFont
                font.pixelSize: root.px(13)
            }
        }

        // ---- other users, under the card (only when there are several)
        ListView {
            id: users
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: card.bottom
            anchors.topMargin: root.px(50)
            orientation: ListView.Horizontal
            interactive: false
            spacing: root.px(8)
            model: userModel
            currentIndex: root.userIndex
            width: Math.min(contentWidth, root.width - root.px(80))
            height: root.px(40)
            // Kept alive when hidden: the card reads the current user from it.
            opacity: count > 1 && root.awake ? 1 : 0
            enabled: opacity > 0
            Behavior on opacity { NumberAnimation { duration: root.normal } }
            delegate: Rectangle {
                id: chip
                required property int index
                required property string name
                required property string realName
                required property string icon
                readonly property bool current: ListView.isCurrentItem
                readonly property string displayName: realName !== "" ? realName : name
                width: chipRow.implicitWidth + root.px(18)
                height: root.px(40)
                radius: height / 2
                color: Qt.rgba(1, 1, 1, current ? 0.2 : chipArea.containsMouse ? 0.14 : 0.08)
                border.width: current ? 1 : 0
                border.color: Qt.rgba(1, 1, 1, 0.25)
                Behavior on color { ColorAnimation { duration: root.fast } }
                Row {
                    id: chipRow
                    anchors.verticalCenter: parent.verticalCenter
                    x: root.px(6)
                    spacing: root.px(8)
                    Avatar {
                        width: root.px(28)
                        height: width
                        source: chip.icon
                        letter: chip.displayName.charAt(0).toUpperCase()
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: chip.displayName
                        color: root.text
                        font.family: root.uiFont
                        font.pixelSize: root.px(14)
                    }
                }
                MouseArea {
                    id: chipArea
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        root.userIndex = chip.index
                        password.text = ""
                        root.failed = false
                        root.wake()
                    }
                }
                Accessible.role: Accessible.Button
                Accessible.name: displayName
            }
        }

        // ---- bottom left: session and keyboard layout
        Row {
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            anchors.margins: root.px(24)
            spacing: root.px(8)
            Pill {
                id: sessionButton
                visible: sessionModel.rowCount() > 1
                height: root.px(@login.barButton@) - root.px(8)
                font: root.uiFont
                textSize: root.px(14)
                pad: root.px(16)
                label: sessionName.text + "  ▾"
                onActivated: { sessionMenu.visible = !sessionMenu.visible; root.wake() }
            }
            Pill {
                visible: keyboard.layouts.length > 1
                height: root.px(@login.barButton@) - root.px(8)
                font: root.uiFont
                textSize: root.px(14)
                pad: root.px(16)
                label: visible ? keyboard.layouts[keyboard.currentLayout].shortName.toUpperCase() : ""
                tip: visible ? keyboard.layouts[keyboard.currentLayout].longName : ""
                onActivated: keyboard.currentLayout = (keyboard.currentLayout + 1) % keyboard.layouts.length
            }
        }
        // Session names are only reachable through a delegate.
        Text { id: sessionName; visible: false }
        Rectangle {
            id: sessionMenu
            visible: false
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            anchors.leftMargin: root.px(24)
            anchors.bottomMargin: root.px(24 + @login.barButton@)
            width: root.px(280)
            height: sessions.height + root.px(12)
            radius: root.px(16)
            color: Qt.rgba(0.08, 0.09, 0.12, 0.92)
            border.color: Qt.rgba(1, 1, 1, 0.14)
            Column {
                id: sessions
                anchors.centerIn: parent
                width: parent.width - root.px(12)
                Repeater {
                    model: sessionModel
                    delegate: Rectangle {
                        required property int index
                        required property string name
                        width: sessions.width
                        height: root.px(34)
                        radius: root.px(10)
                        color: ma.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : "transparent"
                        Component.onCompleted: if (index === root.sessionIndex) sessionName.text = name
                        Glyph {
                            anchors.verticalCenter: parent.verticalCenter
                            x: root.px(10)
                            size: root.px(16)
                            weight: 2
                            color: root.accentHover
                            visible: index === root.sessionIndex
                            d: "M5 12.5 L10 17.5 L19 7"
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            x: root.px(34)
                            text: name
                            color: root.text
                            font.family: root.uiFont
                            font.pixelSize: root.px(14)
                        }
                        MouseArea {
                            id: ma
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: {
                                root.sessionIndex = index
                                sessionName.text = name
                                sessionMenu.visible = false
                                root.wake()
                            }
                        }
                    }
                }
            }
        }

        // ---- bottom right: power
        Row {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: root.px(24)
            spacing: root.px(10)
            RoundButton {
                size: root.px(@login.barButton@)
                font: root.uiFont
                label: qsTr("Sleep")
                visible: sddm.canSuspend
                d: "M19.5 14.6 A8 8 0 1 1 9.4 4.5 A6.6 6.6 0 0 0 19.5 14.6 Z"
                onActivated: sddm.suspend()
            }
            RoundButton {
                size: root.px(@login.barButton@)
                font: root.uiFont
                label: qsTr("Restart")
                visible: sddm.canReboot
                d: "M19.5 12 A7.5 7.5 0 1 1 17.3 6.7 M17.8 3.2 V7.2 H13.8"
                onActivated: sddm.reboot()
            }
            RoundButton {
                size: root.px(@login.barButton@)
                font: root.uiFont
                label: qsTr("Shut Down")
                visible: sddm.canPowerOff
                d: "M7.6 6.6 A7.6 7.6 0 1 0 16.4 6.6 M12 3.5 V11.5"
                onActivated: sddm.powerOff()
            }
        }
    }

    // ---- pieces. Inline components cannot see the outer file's ids: values are passed in or
    // filled in from tokens.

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
            source: av.source !== "" ? "file://" + av.source : ""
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

    // A glass pill with a label (session, keyboard layout).
    component Pill: Rectangle {
        id: pill
        property string font
        property real textSize: 14
        property real pad: 16
        property string label
        property string tip
        signal activated()
        width: lbl.implicitWidth + 2 * pad
        radius: height / 2
        color: Qt.rgba(1, 1, 1, area.containsMouse || activeFocus ? 0.2 : 0.1)
        border.width: activeFocus ? 2 : 1
        border.color: activeFocus ? "@color.dark.accentHover@" : Qt.rgba(1, 1, 1, 0.14)
        activeFocusOnTab: true
        Behavior on color { ColorAnimation { duration: @motion.fast@ } }
        Keys.onReturnPressed: activated()
        Keys.onSpacePressed: activated()
        Accessible.role: Accessible.Button
        Accessible.name: tip !== "" ? tip : label
        Text {
            id: lbl
            anchors.centerIn: parent
            text: pill.label
            color: "@color.dark.text@"
            font.family: pill.font
            font.pixelSize: pill.textSize
        }
        MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onClicked: pill.activated() }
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

    function submit() {
        if (root.busy || !users.currentItem || password.text.length === 0) return
        root.busy = true
        root.failed = false
        idle.stop()
        sddm.login(users.currentItem.name, password.text, root.sessionIndex)
    }

    Connections {
        target: sddm
        function onLoginFailed() {
            root.busy = false
            root.failed = true
            password.text = ""
            shake.start()
            root.wake()
        }
        function onLoginSucceeded() {
            content.opacity = 0
        }
    }

    Component.onCompleted: password.forceActiveFocus()
}
