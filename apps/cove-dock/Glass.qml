// A piece of Cove glass drawn from the Plasma Style: the dock's slab (solid/widgets/panel-
// background) or a label's (solid/widgets/tooltip). The item's own rect is the glass; the shadow
// tiles the style ships for KWin are laid around it, since this window has no Plasma frame for KWin
// to shadow. They are clear under the glass, so it stays see-through. The blur behind it is asked
// for by the dock (Shell.setBlurRegion) with the same corner radius.
import QtQuick
import org.kde.ksvg as KSvg
import org.kde.plasma.core as PlasmaCore

Item {
    id: glass

    property string imagePath: "solid/widgets/panel-background"

    // Shadow reach (S) and the corner tiles' size (S + the glass's corner radius).
    readonly property real shadowSize: top.naturalSize.height
    readonly property real cornerSize: topLeft.naturalSize.width
    readonly property real radius: Math.max(0, cornerSize - shadowSize)
    // The frame's own padding (a label keeps its text this far in).
    readonly property alias margins: frame.margins

    component Tile: KSvg.SvgItem {
        imagePath: glass.imagePath
    }

    Tile {
        id: topLeft
        elementId: "shadow-topleft"
        x: -glass.shadowSize
        y: -glass.shadowSize
        width: glass.cornerSize
        height: glass.cornerSize
    }
    Tile {
        elementId: "shadow-topright"
        x: glass.width - glass.radius
        y: -glass.shadowSize
        width: glass.cornerSize
        height: glass.cornerSize
    }
    Tile {
        elementId: "shadow-bottomleft"
        x: -glass.shadowSize
        y: glass.height - glass.radius
        width: glass.cornerSize
        height: glass.cornerSize
    }
    Tile {
        elementId: "shadow-bottomright"
        x: glass.width - glass.radius
        y: glass.height - glass.radius
        width: glass.cornerSize
        height: glass.cornerSize
    }
    Tile {
        id: top
        elementId: "shadow-top"
        x: glass.radius
        y: -glass.shadowSize
        width: Math.max(0, glass.width - 2 * glass.radius)
        height: glass.shadowSize
    }
    Tile {
        elementId: "shadow-bottom"
        x: glass.radius
        y: glass.height
        width: Math.max(0, glass.width - 2 * glass.radius)
        height: glass.shadowSize
    }
    Tile {
        elementId: "shadow-left"
        x: -glass.shadowSize
        y: glass.radius
        width: glass.shadowSize
        height: Math.max(0, glass.height - 2 * glass.radius)
    }
    Tile {
        elementId: "shadow-right"
        x: glass.width
        y: glass.radius
        width: glass.shadowSize
        height: Math.max(0, glass.height - 2 * glass.radius)
    }

    KSvg.FrameSvgItem {
        id: frame
        anchors.fill: parent
        imagePath: glass.imagePath
    }
}
