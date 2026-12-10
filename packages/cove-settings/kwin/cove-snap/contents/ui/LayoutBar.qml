// The row of layouts: each a miniature of the screen split into zones. `hovered` is
// { layout, zone } or null; `interactive` turns on the pointer (the Meta+Z picker; while a window
// is dragged, main.qml hit-tests with zoneAt() since KWin holds the pointer).
import QtQuick
import org.kde.kirigami as Kirigami
import "Layouts.js" as L

Kirigami.ShadowedRectangle {
    id: bar
    property var hovered: null
    property bool interactive: false
    property real aspect: 16 / 9
    signal picked(int layout, int zone)
    signal hoverChanged(var target)

    readonly property real miniHeight: Kirigami.Units.gridUnit * 2.6
    implicitWidth: row.implicitWidth + Kirigami.Units.largeSpacing * 2
    implicitHeight: row.implicitHeight + Kirigami.Units.largeSpacing * 2

    Kirigami.Theme.colorSet: Kirigami.Theme.View
    Kirigami.Theme.inherit: false
    color: Qt.rgba(Kirigami.Theme.backgroundColor.r, Kirigami.Theme.backgroundColor.g, Kirigami.Theme.backgroundColor.b, 0.92)
    radius: 14 // radius.card
    border.width: 1
    border.color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.1)
    shadow.size: Kirigami.Units.gridUnit * 1.5
    shadow.yOffset: 4
    shadow.color: Qt.rgba(0, 0, 0, 0.3)

    // The zone under a point in this item's coordinates: { layout, zone } or null.
    function zoneAt(x, y) {
        for (let l = 0; l < minis.count; ++l) {
            const mini = minis.itemAt(l);
            const zones = mini.zones;
            for (let z = 0; z < zones.count; ++z) {
                const item = zones.itemAt(z);
                const p = item.mapFromItem(bar, x, y);
                if (item.contains(p))
                    return { layout: l, zone: z };
            }
        }
        return null;
    }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: Kirigami.Units.largeSpacing
        Repeater {
            id: minis
            model: L.layouts.length
            delegate: Item {
                id: mini
                required property int index
                readonly property int layoutIndex: index
                property alias zones: zoneRepeater
                width: Math.round(bar.miniHeight * bar.aspect)
                height: bar.miniHeight
                Repeater {
                    id: zoneRepeater
                    model: L.layouts[mini.layoutIndex]
                    delegate: Rectangle {
                        required property var modelData
                        required property int index
                        readonly property bool lit: bar.hovered !== null
                            && bar.hovered.layout === mini.layoutIndex && bar.hovered.zone === index
                        x: Math.round(modelData[0] * mini.width) + 1.5
                        y: Math.round(modelData[1] * mini.height) + 1.5
                        width: Math.round(modelData[2] * mini.width) - 3
                        height: Math.round(modelData[3] * mini.height) - 3
                        radius: 5
                        color: lit ? Kirigami.Theme.highlightColor
                                   : Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.12)
                        border.width: 1
                        border.color: lit ? Qt.lighter(Kirigami.Theme.highlightColor, 1.2)
                                          : Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.16)
                        Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }
                        MouseArea {
                            anchors.fill: parent
                            enabled: bar.interactive
                            hoverEnabled: true
                            onEntered: bar.hoverChanged({ layout: mini.layoutIndex, zone: parent.index })
                            onExited: if (bar.hovered && bar.hovered.layout === mini.layoutIndex && bar.hovered.zone === parent.index) bar.hoverChanged(null)
                            onClicked: bar.picked(mini.layoutIndex, parent.index)
                        }
                    }
                }
            }
        }
    }
}
