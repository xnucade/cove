/* Installer · Installing (slideshowAPI 2): a breathing Cove mark over a slow light aurora, and
   one short line about Cove at a time. Calamares draws its progress bar and step text beneath
   this (styled in stylesheet.qss as #exec-progress and #exec-message). */
import QtQuick
import "CoveUi.js" as U

Item {
    id: show

    property bool activatedInCalamares: false
    property int current: 0

    function onActivate() { show.current = 0; intro.restart(); }
    function onLeave() { cycle.stop(); }

    readonly property var notes: [
        { title: qsTr("Installing Cove"),
          body: qsTr("This takes a few minutes. Nothing needs you until it's done.") },
        { title: qsTr("Every update can be undone"),
          body: qsTr("Cove takes a snapshot before each update. If something goes wrong, start from an earlier one in the boot menu.") },
        { title: qsTr("Apps from Discover"),
          body: qsTr("Discover installs apps from Flathub and Arch Linux, and keeps all of them up to date.") },
        { title: qsTr("Find anything"),
          body: qsTr("Press Super + Space to search apps, files and settings, or to do quick maths.") },
        { title: qsTr("Light, dark or automatic"),
          body: qsTr("Cove follows the time of day. You can choose a look of your own on first login.") },
        { title: qsTr("Always current"),
          body: qsTr("Cove updates a little at a time, so there's never a big upgrade to wait for.") }
    ]

    Rectangle { anchors.fill: parent; color: U.bg }
    Aurora {
        anchors.fill: parent
        dark: false
        intensity: 1
        running: show.visible
    }
    Rectangle {
        anchors.top: parent.top; width: parent.width; height: 90
        gradient: Gradient {
            GradientStop { position: 0; color: U.bg }
            GradientStop { position: 1; color: Qt.rgba(1, 1, 1, 0) }
        }
    }
    Rectangle {
        anchors.bottom: parent.bottom; width: parent.width; height: 90
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 0) }
            GradientStop { position: 1; color: U.bg }
        }
    }

    Column {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -10
        width: Math.min(parent.width - 96, 560)
        spacing: 0

        CoveMark {
            id: mark
            anchors.horizontalCenter: parent.horizontalCenter
            size: 104
            glow: 0.6
            opacity: 0
            SequentialAnimation on breathe {
                running: show.visible
                loops: Animation.Infinite
                NumberAnimation { from: 0; to: 1; duration: 2200; easing.type: Easing.InOutSine }
                NumberAnimation { from: 1; to: 0; duration: 2200; easing.type: Easing.InOutSine }
            }
            scale: 0.9
        }

        Item { width: 1; height: 44 }

        // The note: old one lifts away, new one rises in.
        Item {
            id: stage
            width: parent.width
            height: 110
            clip: false

            Repeater {
                model: show.notes.length
                Column {
                    id: note
                    required property int index
                    readonly property bool on: index === show.current
                    width: stage.width
                    spacing: 10
                    opacity: on ? 1 : 0
                    property real lift: on ? 0 : (index < show.current ? -16 : 16)
                    transform: Translate { y: note.lift }
                    Behavior on opacity { NumberAnimation { duration: 700; easing.type: Easing.InOutCubic } }
                    Behavior on lift { NumberAnimation { duration: 900; easing.type: Easing.OutCubic } }
                    visible: opacity > 0

                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        text: show.notes[note.index].title
                        color: U.ink
                        font.family: U.font
                        font.pixelSize: 28
                        font.weight: Font.DemiBold
                        font.letterSpacing: -0.6
                    }
                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        text: show.notes[note.index].body
                        color: U.inkSoft
                        font.family: U.font
                        font.pixelSize: 16
                        lineHeight: 1.3
                    }
                }
            }
        }

        // Which note: small dots.
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 7
            opacity: mark.opacity * 0.9
            Repeater {
                model: show.notes.length
                Rectangle {
                    required property int index
                    width: index === show.current ? 18 : 6
                    height: 6
                    radius: 3
                    color: index === show.current ? U.accent : U.lineStrong
                    Behavior on width { NumberAnimation { duration: U.slow; easing.type: Easing.OutCubic } }
                    Behavior on color { ColorAnimation { duration: U.slow } }
                }
            }
        }
    }

    SequentialAnimation {
        id: intro
        ParallelAnimation {
            NumberAnimation { target: mark; property: "opacity"; from: 0; to: 1; duration: 1200; easing.type: Easing.OutCubic }
            NumberAnimation { target: mark; property: "scale"; from: 0.9; to: 1; duration: 1400; easing.type: Easing.OutBack }
        }
        ScriptAction { script: cycle.restart() }
    }

    Timer {
        id: cycle
        interval: 8000
        repeat: true
        onTriggered: show.current = (show.current + 1) % show.notes.length
    }

    // Arrow keys step through the notes.
    focus: true
    Keys.onRightPressed: { show.current = (show.current + 1) % notes.length; cycle.restart(); }
    Keys.onLeftPressed: { show.current = (show.current + notes.length - 1) % notes.length; cycle.restart(); }
    Component.onCompleted: if (!activatedInCalamares) intro.restart()
}
