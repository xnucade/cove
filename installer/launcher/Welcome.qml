/* Cove live welcome: the first thing after the live session starts. The Cove intro plays,
   then two choices rise in under the title.
   Exit code 0 = Try Cove (just close), 10 = Install Cove (the wrapper starts the installer).
   Aurora, CoveMark, Intro and PillButton come from apps/cove-hello (copied in at package time). */
import QtQuick
import QtQuick.Window
import "CoveTokens.js" as T

Window {
    id: win
    visibility: Window.FullScreen
    color: "#04070F"
    title: qsTr("Welcome to Cove")

    property bool leaving: false

    function leave(code) {
        if (leaving) return;
        leaving = true;
        exitCode = code;
        fadeOut.start();
    }
    property int exitCode: 0

    Item {
        id: stage
        anchors.fill: parent

        Intro {
            id: intro
            anchors.fill: parent
            dark: true
            title: qsTr("Welcome to Cove")
            subtitle: qsTr("Try Cove right now without changing anything on this computer, or install it. You can always start the installer later from the dock.")
            Component.onCompleted: start()
            onFinished: choices.show()
        }

        Row {
            id: choices
            anchors.horizontalCenter: parent.horizontalCenter
            y: intro.contentTop + (1 - shown) * 24
            spacing: 16
            opacity: shown
            visible: shown > 0
            enabled: shown === 1

            property real shown: 0
            function show() { reveal.start(); installButton.forceActiveFocus(); }
            NumberAnimation on shown { id: reveal; running: false; to: 1; duration: 700; easing.type: Easing.OutCubic }

            PillButton {
                id: tryButton
                dark: true
                kind: "glass"
                text: qsTr("Try Cove")
                onClicked: win.leave(0)
                KeyNavigation.right: installButton
            }
            PillButton {
                id: installButton
                dark: true
                kind: "solid"
                text: qsTr("Install Cove")
                onClicked: win.leave(10)
                KeyNavigation.left: tryButton
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 36
            opacity: choices.shown * 0.55
            text: qsTr("Use the arrow keys and Enter, or click.")
            color: "#FFFFFF"
            font.family: T.font.ui.family
            font.pixelSize: 13
        }
    }

    // Leaving: everything sinks back into the dark before the window closes.
    SequentialAnimation {
        id: fadeOut
        ParallelAnimation {
            NumberAnimation { target: stage; property: "opacity"; to: 0; duration: 520; easing.type: Easing.InCubic }
            NumberAnimation { target: stage; property: "scale"; to: 1.03; duration: 520; easing.type: Easing.InCubic }
        }
        ScriptAction { script: Qt.exit(win.exitCode) }
    }

    Shortcut { sequence: "Escape"; onActivated: intro.done ? win.leave(0) : intro.skip() }
}
