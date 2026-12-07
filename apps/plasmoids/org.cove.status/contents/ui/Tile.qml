// A quick toggle: an icon in a circle (accent while on), a title and a line of status. Tiles with
// more to show (Wi-Fi, Bluetooth) carry a chevron on the right that opens it.
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3
import "CoveTokens.js" as T

PC3.AbstractButton {
    id: tile

    property string iconName
    property string subtitle
    property bool on: false
    property bool hasDetails: false
    property string detailsText: ""
    signal details()

    implicitHeight: T.status.tileHeight
    hoverEnabled: true
    activeFocusOnTab: true
    Accessible.role: Accessible.CheckBox
    Accessible.checked: on
    Accessible.description: subtitle

    background: Rectangle {
        radius: T.radius.card
        color: Qt.alpha(Kirigami.Theme.textColor,
                        T.status.groupAlpha + (tile.pressed ? T.status.pressAlpha
                                                            : tile.hovered ? T.status.hoverAlpha : 0))
        border.width: tile.visualFocus ? 1.5 : 0
        border.color: Kirigami.Theme.highlightColor
        Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }
    }

    contentItem: RowLayout {
        spacing: 10

        Rectangle {
            Layout.leftMargin: 3
            Layout.preferredWidth: T.status.tileCircle
            Layout.preferredHeight: T.status.tileCircle
            radius: width / 2
            color: tile.on ? Kirigami.Theme.highlightColor
                           : Qt.alpha(Kirigami.Theme.textColor, T.status.offCircleAlpha)
            Behavior on color { ColorAnimation { duration: Kirigami.Units.longDuration } }

            Kirigami.Icon {
                anchors.centerIn: parent
                implicitWidth: Kirigami.Units.iconSizes.small
                implicitHeight: implicitWidth
                source: tile.iconName
                isMask: true
                color: tile.on ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            PC3.Label {
                Layout.fillWidth: true
                text: tile.text
                font.weight: Font.DemiBold
                elide: Text.ElideRight
                textFormat: Text.PlainText
            }
            PC3.Label {
                Layout.fillWidth: true
                text: tile.subtitle
                visible: text.length > 0
                opacity: 0.65
                font: Kirigami.Theme.smallFont
                elide: Text.ElideRight
                textFormat: Text.PlainText
            }
        }

        RoundButton {
            visible: tile.hasDetails
            size: 26
            iconName: "go-next-symbolic"
            text: tile.detailsText
            onClicked: tile.details()
        }
    }
}
