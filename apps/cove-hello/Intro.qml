/* Cove intro: the aurora wakes up, the Cove mark settles in and draws its waves, then a
   greeting cycles through languages and lands on the final title. Any key or click skips to
   the end. Put it full-screen, call start(), and show your own content when finished() fires
   (the mark and title stay where they land; `contentTop` says where free space begins). */
import QtQuick
import QtQuick.Effects
import "CoveTokens.js" as T

Item {
    id: intro

    property bool dark: true
    property string title: qsTr("Welcome to Cove")
    property string subtitle: ""
    // Greetings, in their own scripts (fonts for all of these ship with Cove).
    property var greetings: ["Welcome", "Bienvenue", "Willkommen", "Bienvenido",
                             "Benvenuto", "Добро пожаловать", "Καλώς ήρθατε", "Välkommen"]
    property int greetingMs: 720
    property bool done: false
    // The caller can fold the mark and title away (the aurora stays) when it moves on.
    property real contentOpacity: 1
    // Where the caller's content can start (below the subtitle), in intro coordinates.
    readonly property real contentTop: column.y + column.height + 40

    signal finished()

    readonly property color ink: dark ? "#FFFFFF" : T.light.text
    readonly property color inkSoft: dark ? Qt.rgba(1, 1, 1, 0.68) : T.light.textSecondary

    function start() { timeline.restart(); }
    function skip() {
        if (done) return;
        timeline.stop();
        cycle.stop();
        aurora.intensity = 1;
        mark.fill = 1; mark.draw = 1; mark.scale = 1;
        column.lifted = 1;
        word.text = title; word.reveal = 1;
        sub.opacity = 1;
        land();
    }
    function land() {
        if (done) return;
        done = true;
        finished();
    }

    Aurora { id: aurora; anchors.fill: parent; dark: intro.dark; intensity: 0 }

    Column {
        id: column
        // 0 = mark alone in the middle, 1 = mark lifted with the greeting under it.
        property real lifted: 0
        anchors.horizontalCenter: parent.horizontalCenter
        opacity: intro.contentOpacity
        visible: opacity > 0
        y: (parent.height - mark.height) / 2 - lifted * (wordBox.height + sub.height + spacing * 2) / 2 - lifted * 40
        spacing: 28

        CoveMark {
            id: mark
            anchors.horizontalCenter: parent.horizontalCenter
            size: Math.round(Math.min(intro.width, intro.height) * 0.13)
            fill: 0
            draw: 0
            scale: 0.82
            glow: intro.dark ? 0.7 : 0.4
        }

        Item {
            id: wordBox
            width: intro.width
            height: word.implicitHeight
            opacity: column.lifted

            Text {
                id: word
                // 0 = hidden (soft, wide, low), 1 = settled.
                property real reveal: 0
                readonly property int px: Math.round(Math.min(intro.width, intro.height) * 0.072)
                anchors.horizontalCenter: parent.horizontalCenter
                y: (1 - reveal) * 18
                text: ""
                color: intro.ink
                font.family: T.font.ui.family
                font.pixelSize: px
                font.weight: Font.DemiBold
                font.letterSpacing: -px * 0.03 + (1 - reveal) * px * 0.08
                opacity: reveal
                layer.enabled: reveal < 1
                layer.effect: MultiEffect {
                    blurEnabled: true
                    blurMax: 48
                    blur: 1 - word.reveal
                }
            }
        }

        Text {
            id: sub
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(intro.width - 96, 620)
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            visible: text !== ""
            text: intro.subtitle
            color: intro.inkSoft
            font.family: T.font.ui.family
            font.pixelSize: Math.round(word.px * 0.34)
            lineHeight: 1.25
            opacity: 0
        }
    }

    // Greeting cycle: each word blurs and tightens into place, then dissolves upward.
    property int greetingIndex: 0
    SequentialAnimation {
        id: cycle
        loops: 1
        ScriptAction { script: { word.text = intro.greetings[intro.greetingIndex]; } }
        NumberAnimation { target: word; property: "reveal"; from: 0; to: 1; duration: intro.greetingMs * 0.45; easing.type: Easing.OutCubic }
        PauseAnimation { duration: intro.greetingMs * 0.3 }
        NumberAnimation { target: word; property: "reveal"; to: 0; duration: intro.greetingMs * 0.25; easing.type: Easing.InCubic }
        ScriptAction {
            script: {
                intro.greetingIndex++;
                if (intro.greetingIndex < intro.greetings.length) cycle.restart();
                else finale.start();
            }
        }
    }

    SequentialAnimation {
        id: finale
        ScriptAction { script: { word.text = intro.title; } }
        NumberAnimation { target: word; property: "reveal"; from: 0; to: 1; duration: 900; easing.type: Easing.OutQuint }
        NumberAnimation { target: sub; property: "opacity"; to: 1; duration: 600; easing.type: Easing.OutCubic }
        ScriptAction { script: intro.land() }
    }

    SequentialAnimation {
        id: timeline
        ScriptAction { script: { intro.done = false; intro.greetingIndex = 0; } }
        ParallelAnimation {
            NumberAnimation { target: aurora; property: "intensity"; from: 0; to: 1; duration: 2600; easing.type: Easing.InOutSine }
            SequentialAnimation {
                PauseAnimation { duration: 500 }
                ParallelAnimation {
                    NumberAnimation { target: mark; property: "fill"; from: 0; to: 1; duration: 900; easing.type: Easing.OutCubic }
                    NumberAnimation { target: mark; property: "scale"; from: 0.82; to: 1; duration: 1300; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
                    SequentialAnimation {
                        PauseAnimation { duration: 350 }
                        NumberAnimation { target: mark; property: "draw"; from: 0; to: 1; duration: 1400; easing.type: Easing.InOutCubic }
                    }
                }
            }
        }
        NumberAnimation { target: column; property: "lifted"; from: 0; to: 1; duration: 700; easing.type: Easing.InOutCubic }
        ScriptAction { script: cycle.start() }
    }

    MouseArea { anchors.fill: parent; enabled: !intro.done; onClicked: intro.skip() }
    Keys.onPressed: (event) => { if (!intro.done) { intro.skip(); event.accepted = true; } }
    focus: !done
}
