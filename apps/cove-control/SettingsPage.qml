// The frame of every page: a scrolling column (at most 44 grid units wide, centred) under a
// header with the page's icon tile, a large light title and a one-line summary.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "CoveTokens.js" as T

QQC2.ScrollView {
    id: page
    property string title
    property string subtitle
    property string iconName
    property string tint: "Blue"
    default property alias content: body.data
    readonly property Flickable flickable: page.contentItem as Flickable

    // Called by the window when it opens this page at a section ("wallpaper", …). Pages map
    // section names to items here.
    property var sections: ({})
    function showSection(name, instant) {
        const target = sections[name] || null;
        if (!flickable)
            return;
        const y = target ? target.mapToItem(flickable.contentItem, 0, 0).y - Kirigami.Units.gridUnit : 0;
        const to = Math.max(0, Math.min(y, flickable.contentHeight - flickable.height));
        glide.stop();
        if (instant || Kirigami.Units.longDuration === 0) {
            flickable.contentY = to;
        } else {
            glide.to = to;
            glide.start();
        }
    }
    NumberAnimation {
        id: glide
        target: page.flickable
        property: "contentY"
        duration: Kirigami.Units.longDuration
        easing.type: Easing.OutCubic
    }

    contentWidth: availableWidth
    // The window sizes the page; a fixed size hint here keeps the scroll bar coming and going
    // from feeding back into the page's width.
    implicitWidth: Kirigami.Units.gridUnit * 30
    QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff

    Item {
        width: page.availableWidth
        implicitHeight: column.implicitHeight + Kirigami.Units.gridUnit * 4

        ColumnLayout {
            id: column
            width: Math.min(parent.width - Kirigami.Units.gridUnit * 4, Kirigami.Units.gridUnit * 44)
            x: Math.round((parent.width - width) / 2)
            y: Kirigami.Units.gridUnit * 2
            spacing: Kirigami.Units.gridUnit * 1.5

            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.largeSpacing * 2
                IconTile {
                    visible: page.iconName.length > 0
                    Layout.alignment: Qt.AlignTop
                    size: Kirigami.Units.iconSizes.large
                    iconName: page.iconName
                    tint: page.tint
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing
                    Kirigami.Heading {
                        Layout.fillWidth: true
                        text: page.title
                        level: 1
                        font.weight: Font.Light
                        font.pointSize: T.font.display.size
                        elide: Text.ElideRight
                    }
                    QQC2.Label {
                        Layout.fillWidth: true
                        visible: page.subtitle.length > 0
                        wrapMode: Text.WordWrap
                        text: page.subtitle
                        opacity: 0.7
                    }
                }
            }

            ColumnLayout {
                id: body
                Layout.fillWidth: true
                spacing: Kirigami.Units.gridUnit * 1.5
            }
        }
    }
}
