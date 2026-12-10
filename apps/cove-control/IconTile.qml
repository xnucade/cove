// A rounded square in one of Cove's accent colours with a white symbol: the sidebar's and the
// page headers' icons.
import QtQuick
import org.kde.kirigami as Kirigami
import "CoveTokens.js" as T

Rectangle {
    id: tile
    property string iconName
    property string tint: "Blue"        // an accent name from design/tokens.json
    property int size: Kirigami.Units.iconSizes.medium

    readonly property color base: {
        for (const a of T.accents)
            if (a.name === tile.tint)
                return a.color;
        return T.accents[0].color;
    }
    implicitWidth: size
    implicitHeight: size
    radius: Math.round(size * 0.28)
    gradient: Gradient {
        GradientStop { position: 0; color: Qt.lighter(tile.base, 1.28) }
        GradientStop { position: 1; color: tile.base }
    }
    border.width: 1
    border.color: Qt.rgba(0, 0, 0, 0.08)

    Kirigami.Icon {
        anchors.centerIn: parent
        width: Math.round(tile.size * 0.62)
        height: width
        source: tile.iconName
        isMask: true
        color: "white"
    }
}
