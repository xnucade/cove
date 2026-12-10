/* Installer · Review: one card per step saying what will happen, before anything is written.
   `config` is Calamares' summary Config (summaryModel with roles title and message; the
   message is rich text). */
import io.calamares.core 1.0
import io.calamares.ui 1.0

import QtQuick
import "CoveUi.js" as U

PageScaffold {
    id: page
    glyph: "check"
    compact: true
    title: qsTr("Ready to install")
    subtitle: qsTr("Nothing has changed yet. Check the details below, then select Install to begin.")

    function onActivate() { enter(); }
    function onLeave() { }

    // Pick an icon from the step's name; anything unknown gets a tick.
    function glyphFor(title, index) {
        const t = String(title).toLowerCase();
        if (t.indexOf("locat") >= 0 || t.indexOf("zone") >= 0) return "pin";
        if (t.indexOf("keyboard") >= 0) return "keyboard";
        if (t.indexOf("partition") >= 0 || t.indexOf("disk") >= 0) return "disk";
        if (t.indexOf("user") >= 0 || t.indexOf("account") >= 0) return "user";
        return ["pin", "keyboard", "disk", "user"][index] || "check";
    }

    Column {
        width: parent.width
        spacing: 12

        Repeater {
            model: config.summaryModel
            delegate: Rectangle {
                id: item
                required property int index
                required property string title
                required property string message
                width: parent ? parent.width : 0
                height: Math.max(72, textCol.implicitHeight + 36)
                radius: 18
                color: U.card
                border.width: 1
                border.color: U.line

                // Stagger in after the page.
                opacity: 0
                transform: Translate { id: shift; y: 10 }
                Component.onCompleted: appear.start()
                SequentialAnimation {
                    id: appear
                    PauseAnimation { duration: 120 + item.index * 70 }
                    ParallelAnimation {
                        NumberAnimation { target: item; property: "opacity"; to: 1; duration: U.slow; easing.type: Easing.OutCubic }
                        NumberAnimation { target: shift; property: "y"; to: 0; duration: U.slow; easing.type: Easing.OutCubic }
                    }
                }

                Rectangle {
                    id: tile
                    x: 16; y: 16
                    width: 40; height: 40; radius: 12
                    color: U.accentSoft
                    CoveIcon { anchors.centerIn: parent; kind: page.glyphFor(item.title, item.index); size: 20; color: U.accent }
                }
                Column {
                    id: textCol
                    anchors.left: tile.right
                    anchors.leftMargin: 14
                    anchors.right: parent.right
                    anchors.rightMargin: 18
                    y: 18
                    spacing: 4
                    Text {
                        text: item.title
                        color: U.ink
                        font.family: U.font
                        font.pixelSize: 16
                        font.weight: Font.DemiBold
                    }
                    Text {
                        width: parent.width
                        text: item.message
                        textFormat: Text.StyledText
                        wrapMode: Text.WordWrap
                        color: U.inkSoft
                        linkColor: U.accent
                        font.family: U.font
                        font.pixelSize: U.labelSize
                        lineHeight: 1.25
                    }
                }
            }
        }

        // Disk changes can't be undone; say so once, quietly.
        Row {
            spacing: 8
            topPadding: 4
            CoveIcon { anchors.verticalCenter: parent.verticalCenter; kind: "info"; size: 17; color: U.inkSoft }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: qsTr("Back up anything you need first: changes to disks can't be undone.")
                color: U.inkSoft
                font.family: U.font
                font.pixelSize: U.smallSize
            }
        }
    }
}
