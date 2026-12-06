/* "About This Computer": one small window with the essentials. cove-about collects the facts
   and passes them as JSON (the last command-line argument). Exit code 10 = open the full
   system report (the wrapper starts kinfocenter). */
import QtQuick
import QtQuick.Window
import "CoveTokens.js" as T

Window {
    id: win
    readonly property bool dark: Qt.styleHints.colorScheme === 2  // Qt.ColorScheme.Dark
    readonly property var p: dark ? T.dark : T.light
    readonly property var info: {
        var args = Qt.application.arguments
        try { return JSON.parse(args[args.length - 1]) } catch (e) { return {} }
    }

    title: qsTr("About This Computer")
    width: 420
    height: content.implicitHeight + 72
    minimumWidth: width; maximumWidth: width
    minimumHeight: height; maximumHeight: height
    color: p.surface
    visible: true
    flags: Qt.Dialog

    Shortcut { sequences: [StandardKey.Close, "Escape"]; onActivated: Qt.exit(0) }

    Column {
        id: content
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: 36
        width: parent.width - 64
        spacing: 6

        Image {
            anchors.horizontalCenter: parent.horizontalCenter
            source: "file:///usr/share/icons/hicolor/scalable/apps/cove-logo.svg"
            sourceSize: Qt.size(96, 96)
            Accessible.ignored: true
        }
        Item { width: 1; height: 10 }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "Cove"
            color: win.p.text
            font.family: T.font.display.family
            font.pointSize: T.font.display.size
            font.weight: Font.Light
            Accessible.role: Accessible.Heading
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: qsTr("Version %1").arg(win.info.version || "")
            color: win.p.textSecondary
            font.family: T.font.ui.family
            font.pointSize: T.font.ui.size
        }
        Item { width: 1; height: 16 }

        // Two aligned columns: right-aligned labels, left-aligned values.
        Repeater {
            model: [
                [qsTr("Computer"), win.info.model],
                [qsTr("Processor"), win.info.cpu],
                [qsTr("Memory"), win.info.memory],
                [qsTr("Graphics"), win.info.gpu],
                [qsTr("Startup Disk"), win.info.disk],
                [qsTr("Desktop"), win.info.desktop],
                [qsTr("Kernel"), win.info.kernel]
            ]
            delegate: Row {
                required property var modelData
                visible: !!modelData[1]
                spacing: 12
                Text {
                    width: content.width * 0.36
                    horizontalAlignment: Text.AlignRight
                    text: modelData[0]
                    color: win.p.text
                    font.family: T.font.ui.family
                    font.pointSize: T.font.ui.size
                    font.weight: Font.DemiBold
                }
                Text {
                    width: content.width * 0.64 - 12
                    text: modelData[1] || ""
                    color: win.p.textSecondary
                    font.family: T.font.ui.family
                    font.pointSize: T.font.ui.size
                    wrapMode: Text.Wrap
                }
            }
        }

        Item { width: 1; height: 20 }

        Rectangle {
            id: more
            anchors.horizontalCenter: parent.horizontalCenter
            width: label.implicitWidth + 32
            height: 30
            radius: T.radius.control
            color: area.pressed ? win.p.accentHover : win.p.accent
            border.width: activeFocus ? 2 : 0
            border.color: win.p.text
            activeFocusOnTab: true
            focus: true
            Keys.onReturnPressed: Qt.exit(10)
            Keys.onSpacePressed: Qt.exit(10)
            Accessible.role: Accessible.Button
            Accessible.name: label.text
            Text {
                id: label
                anchors.centerIn: parent
                text: qsTr("More Info…")
                color: win.p.onAccent
                font.family: T.font.ui.family
                font.pointSize: T.font.ui.size
            }
            MouseArea { id: area; anchors.fill: parent; onClicked: Qt.exit(10) }
        }
    }
}
