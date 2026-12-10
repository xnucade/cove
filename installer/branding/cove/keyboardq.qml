/* Installer · Keyboard: layout and variant side by side, the keyboard model, and a box to try
   it in. `config` is Calamares' keyboard Config (keyboardLayoutsModel, keyboardVariantsModel,
   keyboardModelsModel; each has a writable currentIndex). */
import io.calamares.core 1.0
import io.calamares.ui 1.0

import QtQuick
import QtQuick.Controls.Basic
import "CoveUi.js" as U

PageScaffold {
    id: page
    glyph: "keyboard"
    compact: true
    title: qsTr("Choose a keyboard")
    subtitle: qsTr("Pick the layout that matches the keys in front of you, then try it below.")

    function onActivate() { enter(); }
    function onLeave() { }

    function labelAt(model, i) {
        if (!model || i < 0) return "";
        return model.data(model.index(i, 0)) || "";
    }

    Column {
        width: parent.width
        spacing: 14

        Row {
            width: parent.width
            spacing: 12

            Column {
                width: (parent.width - 12) * 0.56
                spacing: 8
                Text {
                    text: qsTr("Layout")
                    color: U.inkSoft
                    font.family: U.font
                    font.pixelSize: U.labelSize
                    font.weight: Font.Medium
                }
                CoveList {
                    id: layouts
                    width: parent.width
                    height: Math.max(200, Math.min(380, page.bodyRoom - 64 - 14 - 30))
                    model: config.keyboardLayoutsModel
                    labelRole: "label"
                    currentIndex: config.keyboardLayoutsModel.currentIndex
                    placeholder: qsTr("Search layouts")
                    onSelected: (i) => config.keyboardLayoutsModel.currentIndex = i
                }
            }
            Column {
                width: (parent.width - 12) * 0.44
                spacing: 8
                Text {
                    text: qsTr("Variant")
                    color: U.inkSoft
                    font.family: U.font
                    font.pixelSize: U.labelSize
                    font.weight: Font.Medium
                }
                CoveList {
                    width: parent.width
                    height: layouts.height
                    model: config.keyboardVariantsModel
                    labelRole: "label"
                    currentIndex: config.keyboardVariantsModel.currentIndex
                    placeholder: qsTr("Search variants")
                    onSelected: (i) => config.keyboardVariantsModel.currentIndex = i
                }
            }
        }

        Row {
            width: parent.width
            spacing: 12

            CoveSelect {
                width: (parent.width - 12) * 0.44
                glyph: "computer"
                label: qsTr("Keyboard model")
                value: page.labelAt(config.keyboardModelsModel, config.keyboardModelsModel.currentIndex)
                model: config.keyboardModelsModel
                labelRole: "label"
                currentIndex: config.keyboardModelsModel.currentIndex
                onChosen: (i) => config.keyboardModelsModel.currentIndex = i
            }

            // Try it: a field that looks like the pickers.
            TextField {
                id: tryIt
                width: (parent.width - 12) * 0.56
                height: 64
                leftPadding: 66
                rightPadding: 16
                font.family: U.font
                font.pixelSize: 16
                color: U.ink
                placeholderText: qsTr("Type here to try your keyboard")
                placeholderTextColor: U.inkFaint
                background: Rectangle {
                    radius: 16
                    color: U.card
                    border.width: tryIt.activeFocus ? 2 : 1
                    border.color: tryIt.activeFocus ? U.accent : U.line
                    Rectangle {
                        x: 13
                        anchors.verticalCenter: parent.verticalCenter
                        width: 38; height: 38; radius: 12
                        color: U.accentSoft
                        CoveIcon { anchors.centerIn: parent; kind: "keyboard"; size: 20; color: U.accent }
                    }
                }
            }
        }
    }
}
