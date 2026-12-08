// What shows above an app in the dock: at first just its name, in a small label. When the pointer
// rests on a running app the label grows into a card of its windows as live previews, each with
// its title; click a preview to bring that window forward, middle-click or the × closes it. While
// an icon is dragged off the dock the label reads "Remove" instead. One card is shared by every
// icon (the dock moves it to whichever icon is hovered), and previews only stream while the card
// is expanded and on screen. The dock draws the label's glass around it.
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQml.Models
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami
import org.kde.taskmanager as TaskManager
import "CoveTokens.js" as T

Item {
    id: card

    readonly property var tk: T.dock

    property TaskManager.TasksModel tasksModel
    property Item task: null
    property bool expanded: false
    property bool shown: false
    property string overrideText: ""
    // Most previews side by side (fewer on a side dock, where the card opens sideways).
    property int maxColumns: tk.previewMax
    readonly property bool hovered: hover.hovered

    signal done()

    readonly property var m: task && task.model ? task.model : ({})
    readonly property bool previews: expanded && task !== null && task.running && overrideText === ""
    readonly property bool group: previews && m.IsGroupParent === true
    readonly property int windowCount: !previews ? 0 : (group ? m.ChildCount : 1)
    readonly property int pad: expanded ? Kirigami.Units.smallSpacing : 0

    function activate(row) {
        if (!task)
            return;
        const index = row < 0 ? tasksModel.makeModelIndex(task.index) : tasksModel.makeModelIndex(task.index, row);
        done();
        tasksModel.requestActivate(index);
    }
    function close(row) {
        if (!task)
            return;
        const single = windowCount <= 1;
        tasksModel.requestClose(row < 0 ? tasksModel.makeModelIndex(task.index) : tasksModel.makeModelIndex(task.index, row));
        if (single)
            done();
    }

    implicitWidth: content.implicitWidth + 2 * pad
    implicitHeight: content.implicitHeight + 2 * pad
    width: implicitWidth
    height: implicitHeight

    HoverHandler {
        id: hover
    }

    ColumnLayout {
        id: content
        x: card.pad
        y: card.pad
        spacing: card.previews ? Kirigami.Units.smallSpacing * 2 : 0

        PC3.Label {
            Layout.fillWidth: true
            Layout.maximumWidth: card.previews ? grid.implicitWidth :Kirigami.Units.gridUnit * 20
            horizontalAlignment: card.previews ? Text.AlignLeft : Text.AlignHCenter
            text: card.overrideText !== "" ? card.overrideText : (card.task ? card.task.appName : "")
            font.weight: card.previews ? Font.DemiBold : Font.Normal
            elide: Text.ElideRight
            textFormat: Text.PlainText
        }

        Grid {
            id: grid
            visible: card.previews
            columns: Math.max(1, Math.min(card.windowCount, card.maxColumns))
            spacing: card.tk.previewGap

            // An app with one window: the task itself is the window.
            Repeater {
                model: card.previews && !card.group ? 1 : 0
                delegate: WindowThumb {
                    title: card.m.display || ""
                    winId: card.m.WinIdList ? card.m.WinIdList[0] : ""
                    geometry: card.m.Geometry || Qt.rect(0, 0, 0, 0)
                    active: card.m.IsActive === true
                    minimized: card.m.IsMinimized === true
                    icon: card.m.decoration || ""
                    streaming: card.shown
                    onActivated: card.activate(-1)
                    onCloseRequested: card.close(-1)
                }
            }

            // An app with several windows: one preview per window.
            Repeater {
                model: DelegateModel {
                    model: card.group ? card.tasksModel : null
                    rootIndex: card.group ? card.tasksModel.makeModelIndex(card.task.index) : card.tasksModel ? card.tasksModel.makeModelIndex(-1) : null
                    delegate: WindowThumb {
                        id: child
                        required property var model
                        required property int index
                        title: model.display || ""
                        winId: model.WinIdList ? model.WinIdList[0] : ""
                        geometry: model.Geometry || Qt.rect(0, 0, 0, 0)
                        active: model.IsActive === true
                        minimized: model.IsMinimized === true
                        icon: model.decoration
                        streaming: card.shown
                        onActivated: card.activate(child.index)
                        onCloseRequested: card.close(child.index)
                    }
                }
            }
        }
    }
}
