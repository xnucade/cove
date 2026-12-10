/* Every installer page: an optional glyph, a large title and a line of explanation over a
   centred content column. Content rises into place each time the page is shown (enter()).
   The page scrolls only if the window is too short for it. */
import QtQuick
import QtQuick.Controls.Basic
import "CoveUi.js" as U

Item {
    id: page

    property string title
    property string subtitle
    property string glyph              // CoveIcon kind shown in a tile above the title
    property bool mark: false          // the Cove mark instead of a glyph tile
    property real maxContentWidth: 760
    property bool backdrop: false      // light aurora behind the page (welcome, done)
    default property alias content: body.data

    property bool compact: false       // glyph beside the title, tighter spacing (pages with lists)
    readonly property real contentWidth: Math.min(width - 96, maxContentWidth)
    // Height left for the body when nothing scrolls; pages with lists size them from this.
    readonly property real bodyRoom: flick.height - header.height - column.spacing - (compact ? 56 : 80)

    function enter() {
        rise.restart();
    }

    Rectangle { anchors.fill: parent; color: U.bg }

    Loader {
        anchors.fill: parent
        active: page.backdrop
        sourceComponent: Item {
            Aurora { anchors.fill: parent; dark: false; intensity: 0.9 }
            // Fade into the bars above and below so there is no seam.
            Rectangle {
                anchors.top: parent.top; width: parent.width; height: 80
                gradient: Gradient {
                    GradientStop { position: 0; color: U.bg }
                    GradientStop { position: 1; color: Qt.rgba(1, 1, 1, 0) }
                }
            }
            Rectangle {
                anchors.bottom: parent.bottom; width: parent.width; height: 80
                gradient: Gradient {
                    GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 0) }
                    GradientStop { position: 1; color: U.bg }
                }
            }
        }
    }

    Flickable {
        id: flick
        anchors.fill: parent
        contentWidth: width
        contentHeight: Math.max(height, column.implicitHeight + 96)
        interactive: contentHeight > height
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        ScrollBar.vertical: ScrollBar { policy: flick.interactive ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff }

        Column {
            id: column
            width: page.contentWidth
            x: (flick.width - width) / 2
            y: Math.max(page.compact ? 28 : 40, (flick.height - implicitHeight) / 2 - 12)
            spacing: page.compact ? 24 : 32

            property real progress: 1
            opacity: progress
            transform: Translate { y: (1 - column.progress) * 22 }

            Column {
                id: header
                width: parent.width
                spacing: 12

                Rectangle {
                    visible: page.glyph !== "" && !page.compact
                    width: 52; height: 52; radius: 16
                    color: U.accentSoft
                    CoveIcon { anchors.centerIn: parent; kind: page.glyph; color: U.accent; size: 26; weight: 2 }
                }
                CoveMark {
                    visible: page.mark
                    size: 64
                    glow: 0.35
                }
                Item { width: 1; height: (page.glyph !== "" && !page.compact) || page.mark ? 4 : 0 }
                Text {
                    width: parent.width
                    leftPadding: page.compact && page.glyph !== "" ? 58 : 0
                    text: page.title
                    wrapMode: Text.WordWrap
                    color: U.ink
                    font.family: U.font
                    font.pixelSize: U.titleSize
                    font.weight: Font.DemiBold
                    font.letterSpacing: -0.8
                    Accessible.role: Accessible.Heading
                    Rectangle {
                        visible: page.compact && page.glyph !== ""
                        anchors.verticalCenter: parent.verticalCenter
                        width: 44; height: 44; radius: 14
                        color: U.accentSoft
                        CoveIcon { anchors.centerIn: parent; kind: page.glyph; color: U.accent; size: 22; weight: 2 }
                    }
                }
                Text {
                    width: Math.min(parent.width, 620)
                    visible: text !== ""
                    text: page.subtitle
                    wrapMode: Text.WordWrap
                    color: U.inkSoft
                    font.family: U.font
                    font.pixelSize: U.bodySize
                    lineHeight: 1.3
                }
            }

            Item {
                id: body
                width: parent.width
                implicitHeight: childrenRect.height
                height: implicitHeight
            }
        }
    }

    NumberAnimation {
        id: rise
        target: column
        property: "progress"
        from: 0; to: 1
        duration: 560
        easing.type: Easing.OutCubic
    }
}
