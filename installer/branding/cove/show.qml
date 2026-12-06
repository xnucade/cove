/* Cove installer slideshow (slideshowAPI 2). Calamares shows its own progress bar and step text
   beneath this; slides advance every 9 s, or with the arrow keys. */
import QtQuick
import calamares.slideshow 1.0
import "CoveTokens.js" as T

Presentation {
    id: presentation
    readonly property var p: T.light

    function onActivate() { presentation.currentSlide = 0; advance.restart() }
    function onLeave() { advance.stop() }

    Timer {
        id: advance
        interval: 9000
        repeat: true
        running: presentation.activatedInCalamares
        onTriggered: presentation.goToNextSlide()
    }

    Rectangle { anchors.fill: parent; color: presentation.p.surface; z: -1 }

    component CoveSlide: Slide {
        id: s
        // Inline components cannot see the outer file's ids, so the palette comes in here.
        readonly property var p: T.light
        property string heading
        property string body
        property string glyph
        Column {
            anchors.centerIn: parent
            width: Math.min(parent.width * 0.7, 560)
            spacing: 18
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 72; height: 72; radius: T.radius.card
                color: s.p.background
                border.color: s.p.border
                Text {
                    anchors.centerIn: parent
                    text: s.glyph
                    font.pointSize: 28
                    color: s.p.accent
                }
            }
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: s.heading
                color: s.p.text
                font.family: T.font.display.family
                font.pointSize: 22
                font.weight: Font.Light
                wrapMode: Text.WordWrap
            }
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: s.body
                color: s.p.textSecondary
                font.family: T.font.ui.family
                font.pointSize: T.font.ui.size + 2
                lineHeight: 1.25
                wrapMode: Text.WordWrap
            }
        }
    }

    CoveSlide {
        glyph: "≈"
        heading: qsTr("Welcome to Cove")
        body: qsTr("A calm, focused desktop built on Arch Linux and KDE Plasma. This takes a few minutes; nothing needs your attention until it's done.")
    }
    CoveSlide {
        glyph: "⟲"
        heading: qsTr("Every update is undoable")
        body: qsTr("Cove snapshots your system before each update. If something goes wrong, pick an earlier snapshot from the boot menu (hold Shift while starting) and keep it.")
    }
    CoveSlide {
        glyph: "▦"
        heading: qsTr("Apps from Discover")
        body: qsTr("Discover is Cove's app store. It installs apps from Flathub and Arch Linux and keeps everything up to date.")
    }
    CoveSlide {
        glyph: "⌕"
        heading: qsTr("Find anything")
        body: qsTr("Press Super + Space to search apps, files, settings and the web, or to do quick maths and unit conversions.")
    }
    CoveSlide {
        glyph: "◐"
        heading: qsTr("Light, dark or automatic")
        body: qsTr("Cove follows the time of day by default. Change it any time in System Settings → Colours & Themes.")
    }
}
