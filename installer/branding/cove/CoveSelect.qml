/* A row that shows the current choice and opens a searchable list in a popover. */
import QtQuick
import QtQuick.Controls.Basic
import "CoveUi.js" as U

AbstractButton {
    id: sel

    property string label            // what is being chosen ("Language")
    property string value            // the current choice, as shown
    property string glyph: ""
    property var model
    property string labelRole: "label"
    property int currentIndex: -1
    property var labelFn: null
    property bool searchable: true
    signal chosen(int index)

    implicitHeight: 64
    implicitWidth: 320
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    onClicked: pop.open()
    Keys.onReturnPressed: pop.open()
    Keys.onSpacePressed: pop.open()
    Accessible.role: Accessible.ComboBox
    Accessible.name: label + ": " + value

    background: Rectangle {
        radius: 16
        color: sel.hovered ? "#FBFCFE" : U.card
        border.width: sel.visualFocus ? 2 : 1
        border.color: sel.visualFocus ? U.accent : sel.hovered ? U.lineStrong : U.line
    }

    contentItem: Item {
        Rectangle {
            id: tile
            visible: sel.glyph !== ""
            width: visible ? 38 : 0; height: 38; radius: 12
            x: 4
            anchors.verticalCenter: parent.verticalCenter
            color: U.accentSoft
            CoveIcon { anchors.centerIn: parent; kind: sel.glyph; color: U.accent; size: 20 }
        }
        Column {
            anchors.left: tile.right
            anchors.leftMargin: sel.glyph !== "" ? 14 : 8
            anchors.right: chev.left
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            Text {
                text: sel.label
                color: U.inkSoft
                font.family: U.font
                font.pixelSize: U.smallSize
            }
            Text {
                width: parent.width
                text: sel.value
                elide: Text.ElideRight
                color: U.ink
                font.family: U.font
                font.pixelSize: 16
                font.weight: Font.Medium
            }
        }
        CoveIcon {
            id: chev
            anchors.right: parent.right
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            kind: "chevron-down"
            color: U.inkSoft
            size: 18
        }
    }

    Popup {
        id: pop
        y: sel.height + 8
        width: Math.max(sel.width, 320)
        height: Math.min(420, (sel.Window.height || 800) * 0.6)
        padding: 0
        modal: false
        focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutsideParent
        onOpened: { listCard.scrollToCurrent(); listCard.focusInput(); }

        enter: Transition {
            ParallelAnimation {
                NumberAnimation { property: "opacity"; from: 0; to: 1; duration: U.normal; easing.type: Easing.OutCubic }
                NumberAnimation { property: "scale"; from: 0.97; to: 1; duration: U.normal; easing.type: Easing.OutCubic }
            }
        }
        exit: Transition { NumberAnimation { property: "opacity"; to: 0; duration: U.fast } }

        background: Rectangle {
            radius: U.radiusCard
            color: U.card
            border.width: 1
            border.color: U.line
            // Shadow: three stacked soft layers.
            Repeater {
                model: 3
                Rectangle {
                    z: -1
                    anchors.fill: parent
                    anchors.margins: -(index + 1) * 3
                    anchors.topMargin: -(index + 1) * 2
                    anchors.bottomMargin: -(index + 1) * 5
                    radius: U.radiusCard + (index + 1) * 3
                    color: Qt.rgba(11 / 255, 16 / 255, 32 / 255, 0.035)
                }
            }
        }

        contentItem: CoveList {
            id: listCard
            color: "transparent"
            border.width: 0
            model: sel.model
            labelRole: sel.labelRole
            labelFn: sel.labelFn
            currentIndex: sel.currentIndex
            searchable: sel.searchable
            onSelected: (i) => { sel.chosen(i); pop.close(); sel.forceActiveFocus(); }
        }
    }
}
