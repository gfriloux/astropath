// Small action button (icon) for a thread's inline action row.
// Built on StateLayer (DMS): ripple + hover/press state layer + tooltip, all of which
// already honor reduced motion and the enableRippleEffects setting.
import QtQuick
import qs.Common
import qs.DCommon.Widgets

StyledRect {
    id: btn

    property string icon: ""
    property color hoverColor: Theme.surfaceText
    property string tooltip: ""

    signal triggered

    width: 28
    height: 28
    radius: Theme.cornerRadius
    color: Theme.surfaceContainerHigh

    DIcon {
        anchors.centerIn: parent
        name: btn.icon
        size: Theme.fontSizeMedium
        color: stateLayer.containsMouse ? btn.hoverColor : Theme.surfaceText
    }

    StateLayer {
        id: stateLayer
        stateColor: btn.hoverColor
        cornerRadius: btn.radius
        tooltipText: btn.tooltip
        onClicked: btn.triggered()
    }
}
