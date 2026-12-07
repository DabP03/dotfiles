import QtQuick
import Quickshell
import Quickshell.Wayland

import "../services/"
import "../widgets/"

// Dock windows, one per screen. Declare once in shell.qml:  Dock {}
//
// The window is a fixed tall surface so magnified icons have headroom; the
// input mask follows the dock row (or the thin reveal strip when auto-hidden),
// so the empty area above the dock never blocks clicks.
Scope {
    id: root

    Variants {
        model: Quickshell.screens

        delegate: PanelWindow {
            id: win

            required property var modelData

            screen: modelData
            color: "transparent"
            implicitHeight: 170

            anchors {
                left: true
                right: true
                bottom: true
            }

            exclusionMode: ExclusionMode.Normal
            exclusiveZone: DockService.style === "docked" ? content.dockHeight : 0

            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.namespace: "quickshell-dock"

            mask: Region { item: content.inputItem }

            DockContent {
                id: content
                anchors.fill: parent
                panelWindow: win
            }
        }
    }
}
