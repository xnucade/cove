/* Cove first-login welcome. The intro plays, then two short pages: choose a look, and a few
   things worth knowing. It never blocks: Escape skips it at any point.
   Exit code: 20 = Light, 21 = Dark, 22 = Automatic, 0 = skipped (cove-hello applies the look). */
import QtQuick
import QtQuick.Shapes
import QtQuick.Window
import "CoveTokens.js" as T

Window {
    id: win
    visibility: Window.FullScreen
    color: "#04070F"
    title: qsTr("Welcome")

    property int page: 0            // 0 intro, 1 look, 2 ready
    property string look: "auto"
    property int exitCode: 0
    readonly property Item introItem: intro

    function go(next) { page = next; }
    function leave(code) {
        if (fadeOut.running) return;
        exitCode = code;
        fadeOut.start();
    }

    Item {
        id: stage
        anchors.fill: parent

        Intro {
            id: intro
            anchors.fill: parent
            dark: true
            title: qsTr("Welcome to Cove")
            subtitle: qsTr("Your new desktop is ready. Let's make it yours — it only takes a moment.")
            Component.onCompleted: start()
            onFinished: startButton.forceActiveFocus()
            // Fold the mark and title away once the next page arrives; the aurora stays.
            contentOpacity: win.page === 0 ? 1 : 0
            Behavior on contentOpacity { NumberAnimation { duration: 450; easing.type: Easing.OutCubic } }
        }

        PillButton {
            id: startButton
            anchors.horizontalCenter: parent.horizontalCenter
            y: intro.contentTop + (1 - shown) * 24
            property real shown: intro.done && win.page === 0 ? 1 : 0
            Behavior on shown { NumberAnimation { duration: 600; easing.type: Easing.OutCubic } }
            opacity: shown
            visible: shown > 0
            dark: true
            text: qsTr("Get Started")
            onClicked: win.go(1)
        }

        Page {
            id: lookPage
            active: win.page === 1
            heading: qsTr("Choose a look")
            body: qsTr("Automatic switches between light and dark with the time of day. You can change this any time in Appearance.")

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 24
                Repeater {
                    model: [
                        { key: "light", label: qsTr("Light") },
                        { key: "dark", label: qsTr("Dark") },
                        { key: "auto", label: qsTr("Automatic") }
                    ]
                    LookCard {
                        required property var modelData
                        required property int index
                        key: modelData.key
                        label: modelData.label
                        selected: win.look === key
                        onPicked: win.look = key
                    }
                }
            }

            PillButton {
                id: lookNext
                anchors.horizontalCenter: parent.horizontalCenter
                dark: true
                text: qsTr("Continue")
                onClicked: win.go(2)
            }
        }

        Page {
            id: readyPage
            active: win.page === 2
            heading: qsTr("You're all set")
            body: qsTr("A few things that make Cove feel like home:")

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 20
                Tip { glyph: "search"; title: qsTr("Search everything"); text: qsTr("Press Super + Space to find apps, files and settings.") }
                Tip { glyph: "grid"; title: qsTr("All your apps"); text: qsTr("The grid at the start of the dock opens every app.") }
                Tip { glyph: "undo"; title: qsTr("Undo any update"); text: qsTr("Cove snapshots the system before updates. Hold Shift at startup to go back.") }
            }

            PillButton {
                id: finishButton
                anchors.horizontalCenter: parent.horizontalCenter
                dark: true
                text: qsTr("Start Using Cove")
                onClicked: win.leave(win.look === "light" ? 20 : win.look === "dark" ? 21 : 22)
            }
        }
    }

    onPageChanged: {
        if (page === 1) Qt.callLater(() => lookNext.forceActiveFocus());
        if (page === 2) Qt.callLater(() => finishButton.forceActiveFocus());
    }

    // Leaving: the stage lifts and dissolves into the desktop.
    SequentialAnimation {
        id: fadeOut
        ParallelAnimation {
            NumberAnimation { target: stage; property: "opacity"; to: 0; duration: 700; easing.type: Easing.InCubic }
            NumberAnimation { target: stage; property: "scale"; to: 1.04; duration: 700; easing.type: Easing.InCubic }
        }
        ScriptAction { script: Qt.exit(win.exitCode) }
    }

    Shortcut {
        sequences: ["Escape"]
        onActivated: intro.done ? win.leave(win.page === 0 ? 0 : (win.look === "light" ? 20 : win.look === "dark" ? 21 : 22)) : intro.skip()
    }

    // ---- pieces -------------------------------------------------------------------------

    // A page that slides up into the middle of the screen when active.
    component Page: Column {
        id: pg
        property bool active: false
        property string heading
        property string body
        width: parent.width
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: (1 - shown) * 40
        spacing: 36
        property real shown: active ? 1 : 0
        Behavior on shown { NumberAnimation { duration: 650; easing.type: Easing.OutCubic } }
        opacity: shown
        visible: shown > 0
        enabled: active

        Column {
            width: parent.width
            spacing: 14
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: pg.heading
                color: "#FFFFFF"
                font.family: T.font.ui.family
                font.pixelSize: 44
                font.weight: Font.DemiBold
                font.letterSpacing: -1.2
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(parent.width - 96, 600)
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: pg.body
                color: Qt.rgba(1, 1, 1, 0.68)
                font.family: T.font.ui.family
                font.pixelSize: 18
                lineHeight: 1.25
            }
        }
    }

    // A miniature desktop in light, dark or half-and-half.
    component LookCard: Item {
        id: card
        property string key
        property string label
        property bool selected: false
        signal picked()
        width: 240
        height: 210
        activeFocusOnTab: true
        Keys.onSpacePressed: picked()
        Keys.onReturnPressed: picked()
        Keys.onLeftPressed: nextItemInFocusChain(false).forceActiveFocus()
        Keys.onRightPressed: nextItemInFocusChain(true).forceActiveFocus()
        Accessible.role: Accessible.RadioButton
        Accessible.name: label
        Accessible.checked: selected

        Rectangle {
            id: frame
            width: parent.width
            height: 150
            radius: 18
            color: "transparent"
            border.width: card.selected ? 3 : 1
            border.color: card.selected ? "#FFFFFF" : Qt.rgba(1, 1, 1, card.activeFocus ? 0.6 : 0.2)
            scale: hover.hovered && !card.selected ? 1.03 : 1
            Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

            Item {
                id: screen
                anchors.fill: parent
                anchors.margins: 7
                clip: true
                // Two halves; Automatic shows one of each.
                Repeater {
                    model: 2
                    Item {
                        readonly property bool darkHalf: card.key === "dark" || (card.key === "auto" && index === 1)
                        readonly property var p: darkHalf ? T.dark : T.light
                        x: card.key === "auto" ? index * screen.width / 2 : 0
                        width: card.key === "auto" ? screen.width / 2 : screen.width
                        height: screen.height
                        clip: true
                        visible: card.key === "auto" || index === 0
                        Item {
                            x: -parent.x
                            width: screen.width
                            height: screen.height
                            Rectangle {
                                anchors.fill: parent
                                radius: 12
                                gradient: Gradient {
                                    GradientStop { position: 0; color: darkHalf ? "#1B2A55" : "#9CC3FF" }
                                    GradientStop { position: 1; color: darkHalf ? "#0B1024" : "#E8D9F5" }
                                }
                            }
                            // Top bar.
                            Rectangle { x: 8; y: 6; width: parent.width - 16; height: 8; radius: 4; color: p.surface; opacity: 0.75 }
                            // A window.
                            Rectangle {
                                x: 26; y: 24; width: parent.width - 70; height: 76; radius: 8
                                color: p.surface
                                Row { x: 7; y: 6; spacing: 3
                                    Repeater { model: 3; Rectangle { width: 5; height: 5; radius: 2.5; color: p.border } } }
                                Rectangle { x: 10; y: 20; width: parent.width * 0.5; height: 5; radius: 2.5; color: p.textSecondary; opacity: 0.5 }
                                Rectangle { x: 10; y: 30; width: parent.width * 0.7; height: 5; radius: 2.5; color: p.textSecondary; opacity: 0.3 }
                                Rectangle { x: 10; y: 40; width: parent.width * 0.6; height: 5; radius: 2.5; color: p.textSecondary; opacity: 0.3 }
                            }
                            // Dock.
                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: parent.height - 20; width: 96; height: 14; radius: 7
                                color: p.surface; opacity: 0.8
                                Row { anchors.centerIn: parent; spacing: 4
                                    Repeater { model: 6; Rectangle { width: 9; height: 9; radius: 3; color: index === 0 ? T.brand.shallow : p.border } } }
                            }
                        }
                    }
                }
            }
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: frame.bottom
            anchors.topMargin: 16
            spacing: 8
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 18; height: 18; radius: 9
                color: card.selected ? "#FFFFFF" : "transparent"
                border.width: card.selected ? 0 : 1.5
                border.color: Qt.rgba(1, 1, 1, 0.5)
                Rectangle { anchors.centerIn: parent; width: 8; height: 8; radius: 4; color: "#0B1430"; visible: card.selected }
            }
            Text {
                text: card.label
                color: "#FFFFFF"
                font.family: T.font.ui.family
                font.pixelSize: 16
                font.weight: card.selected ? Font.DemiBold : Font.Normal
            }
        }

        HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: { card.forceActiveFocus(); card.picked(); } }
    }

    // A frosted tile with a glyph, a title and a line of text.
    component Tip: Rectangle {
        id: tip
        property string glyph
        property string title
        property string text
        width: 250
        height: 190
        radius: 22
        color: Qt.rgba(1, 1, 1, 0.07)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.14)
        Column {
            anchors.fill: parent
            anchors.margins: 22
            spacing: 10
            Rectangle {
                width: 44; height: 44; radius: 14
                color: Qt.rgba(1, 1, 1, 0.12)
                TipIcon { anchors.centerIn: parent; kind: tip.glyph }
            }
            Text {
                text: tip.title
                color: "#FFFFFF"
                font.family: T.font.ui.family
                font.pixelSize: 17
                font.weight: Font.DemiBold
            }
            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                text: tip.text
                color: Qt.rgba(1, 1, 1, 0.68)
                font.family: T.font.ui.family
                font.pixelSize: 14
                lineHeight: 1.2
            }
        }
    }

    // Line icons for the tips, drawn on a 24-unit grid.
    component TipIcon: Shape {
        id: ic
        property string kind
        width: 24
        height: 24
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: "#FFFFFF"
            strokeWidth: 2
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg {
                path: ic.kind === "search" ? "M10.5 4 A6.5 6.5 0 1 1 10.49 4 M15.5 15.5 L20 20"
                    : ic.kind === "grid" ? "M4 4 h5 v5 h-5 z M15 4 h5 v5 h-5 z M4 15 h5 v5 h-5 z M15 15 h5 v5 h-5 z"
                    : "M5 9 h10 a5 5 0 0 1 0 10 h-6 M8.5 5.5 L5 9 L8.5 12.5"
            }
        }
    }
}
