// "More … settings ›": opens one of KDE's detailed pages on its own.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

QQC2.AbstractButton {
    id: link
    property string page        // a KDE settings page id, e.g. "kcm_kscreen"
    Layout.alignment: Qt.AlignRight
    hoverEnabled: true
    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight + Kirigami.Units.smallSpacing * 2
    Accessible.role: Accessible.Link
    onClicked: system.openPage(page)

    contentItem: RowLayout {
        id: row
        spacing: 2
        QQC2.Label {
            text: link.text
            color: Kirigami.Theme.linkColor
            font.underline: link.hovered || link.visualFocus
        }
        Kirigami.Icon {
            implicitWidth: Kirigami.Units.iconSizes.small
            implicitHeight: implicitWidth
            source: "go-next-symbolic"
            color: Kirigami.Theme.linkColor
        }
    }
}
