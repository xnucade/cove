// The hover card for a running app: its name, then each of its windows as a live preview with
// its title. Click a preview to bring that window forward; middle-click or the × closes it. One
// card is shared by every icon in the dock (Plasma moves it into whichever tooltip is showing),
// and previews only stream while the card is on screen.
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

    property TaskManager.TasksModel tasksModel
    property int location
    property Item task: null
    property bool shown: false

    readonly property var tk: T.dock
    readonly property bool group: task !== null && task.model.IsGroupParent === true
    readonly property int windowCount: task === null ? 0 : (group ? task.model.ChildCount : 1)
    readonly property int pad: Kirigami.Units.smallSpacing

    function showFor(t) {
        task = t;
    }
    function setShown(t, s) {
        if (t === task)
            shown = s;
    }
    function hideFor(t) {
        if (t)
            t.hideImmediately();
        shown = false;
    }
    function activate(row) {
        if (!task)
            return;
        const index = row < 0 ? tasksModel.makeModelIndex(task.index) : tasksModel.makeModelIndex(task.index, row);
        task.hideImmediately();
        tasksModel.requestActivate(index);
    }
    function close(row) {
        if (!task)
            return;
        tasksModel.requestClose(row < 0 ? tasksModel.makeModelIndex(task.index) : tasksModel.makeModelIndex(task.index, row));
        if (windowCount <= 1)
            task.hideImmediately();
    }

    implicitWidth: content.implicitWidth + 2 * pad
    implicitHeight: content.implicitHeight + 2 * pad
    width: implicitWidth
    height: implicitHeight

    ColumnLayout {
        id: content
        x: card.pad
        y: card.pad
        spacing: Kirigami.Units.smallSpacing * 2

        PC3.Label {
            Layout.fillWidth: true
            Layout.maximumWidth: grid.implicitWidth
            text: card.task ? (card.task.model.AppName || card.task.model.display || "") : ""
            font.weight: Font.DemiBold
            elide: Text.ElideRight
            textFormat: Text.PlainText
        }

        Grid {
            id: grid
            columns: Math.max(1, Math.min(card.windowCount, card.tk.previewMax))
            spacing: card.tk.previewGap

            // An app with one window: the task itself is the window.
            Repeater {
                model: card.task && !card.group ? 1 : 0
                delegate: WindowThumb {
                    title: card.task.model.display || ""
                    winId: card.task.model.WinIdList ? card.task.model.WinIdList[0] : ""
                    geometry: card.task.model.Geometry || Qt.rect(0, 0, 0, 0)
                    active: card.task.model.IsActive === true
                    minimized: card.task.model.IsMinimized === true
                    icon: card.task.model.decoration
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
