// A small window over the page (a modal popup in a card): the base of Picker and the password form.
import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import "CoveTokens.js" as T

QQC2.Popup {
    id: sheet
    parent: QQC2.Overlay.overlay
    anchors.centerIn: parent
    modal: true
    focus: true
    padding: Kirigami.Units.largeSpacing * 2

    QQC2.Overlay.modal: Rectangle { color: Qt.rgba(0, 0, 0, 0.3) }

    enter: Transition {
        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Kirigami.Units.shortDuration }
        NumberAnimation { property: "scale"; from: 0.96; to: 1; duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic }
    }
    exit: Transition {
        NumberAnimation { property: "opacity"; from: 1; to: 0; duration: Kirigami.Units.shortDuration }
    }

    background: Kirigami.ShadowedRectangle {
        Kirigami.Theme.colorSet: Kirigami.Theme.View
        Kirigami.Theme.inherit: false
        color: Kirigami.Theme.backgroundColor
        radius: T.radius.card
        border.width: 1
        border.color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.1)
        shadow.size: Kirigami.Units.gridUnit * 2
        shadow.yOffset: Kirigami.Units.smallSpacing
        shadow.color: Qt.rgba(0, 0, 0, 0.3)
    }
}
