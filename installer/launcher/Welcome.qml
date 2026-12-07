/* Cove live welcome: the first thing after the live session starts.
   Exit code 0 = Try Cove (just close), 10 = Install Cove (the wrapper starts the installer). */
import QtQuick
import QtQuick.Controls
import QtQuick.Window
import "CoveTokens.js" as T

Window {
    id: win
    readonly property var p: T.light
    readonly property int dur: T.motion.normal
    visibility: Window.FullScreen
    color: p.background
    title: qsTr("Welcome to Cove")

    Image {
        anchors.fill: parent
        source: "file:///usr/share/wallpapers/" + T.defaultWallpaper + "/contents/images/" + T.wallpaperImage
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }

    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(parent.width - 64, 520)
        height: content.implicitHeight + 80
        radius: T.radius.card + 6
        color: win.p.surface
        opacity: 0
        scale: 0.98
        Component.onCompleted: { opacity = 1; scale = 1; tryButton.forceActiveFocus() }
        Behavior on opacity { NumberAnimation { duration: win.dur * 2; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: win.dur * 2; easing.type: Easing.OutCubic } }
        border.color: win.p.border

        Column {
            id: content
            anchors.centerIn: parent
            width: parent.width - 80
            spacing: 14

            Image {
                anchors.horizontalCenter: parent.horizontalCenter
                source: "file:///usr/share/icons/hicolor/scalable/apps/cove-logo.svg"
                sourceSize.width: 88
                sourceSize.height: 88
                Accessible.ignored: true
            }
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: qsTr("Welcome to Cove")
                color: win.p.text
                font.family: T.font.display.family
                font.pointSize: T.font.display.size
                font.weight: Font.Light
                Accessible.role: Accessible.Heading
            }
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: qsTr("Try Cove without changing anything on this computer, or install it now. You can start the installer later from the dock.")
                color: win.p.textSecondary
                font.family: T.font.ui.family
                font.pointSize: T.font.ui.size + 2
                lineHeight: 1.2
            }
            Item { width: 1; height: 12 }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 12
                CoveButton { id: tryButton; text: qsTr("Try Cove"); onClicked: Qt.exit(0); KeyNavigation.right: installButton }
                CoveButton { id: installButton; text: qsTr("Install Cove"); primary: true; onClicked: Qt.exit(10); KeyNavigation.left: tryButton }
            }
        }
    }

    Shortcut { sequence: "Escape"; onActivated: Qt.exit(0) }

    component CoveButton: Button {
        id: b
        // Inline components cannot see the outer file's ids, so the palette comes in here.
        readonly property var p: T.light
        property bool primary: false
        implicitWidth: 168
        implicitHeight: 44
        font.family: T.font.ui.family
        font.pointSize: T.font.ui.size + 2
        contentItem: Text {
            text: b.text; font: b.font
            color: b.primary ? b.p.onAccent : b.p.text
            horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
            radius: T.radius.control + 2
            color: b.primary ? (b.down ? Qt.darker(b.p.accent, 1.15) : (b.hovered ? b.p.accentHover : b.p.accent))
                             : (b.down ? b.p.chrome : (b.hovered ? b.p.background : b.p.surface))
            border.width: b.activeFocus ? 2 : (b.primary ? 0 : 1)
            border.color: b.activeFocus ? (b.primary ? b.p.onAccent : b.p.accent) : b.p.border
            Behavior on color { ColorAnimation { duration: T.motion.fast } }
        }
        Keys.onReturnPressed: clicked()
        Keys.onEnterPressed: clicked()
        Keys.onSpacePressed: clicked()
        Accessible.name: text
    }
}
