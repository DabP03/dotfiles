pragma Singleton

import Quickshell
import Quickshell.Wayland
import QtQuick
import Quickshell.Io

Singleton {
    id: root

    readonly property Monitor monitor: Monitor {}
    readonly property Inhibitor inhibitor:  Inhibitor {}

    component Monitor: QtObject {
        readonly property bool isIdle: idleMonitor.isIdle
        readonly property real timeout: idleMonitor.timeout
        readonly property bool enabled: idleMonitor.enabled
    }

    component Inhibitor: QtObject {
        readonly property bool enabled: idleInhibitor.enabled
        function toggle(): void {
            idleInhibitor.enabled = !idleInhibitor.enabled
        }
    }

    function setWindow(window: QtObject): void {
        // First PanelWindow wins: every Variants delegate calls this, and
        // the last one would otherwise steal the inhibitor's window.
        if (!idleInhibitor.window)
            idleInhibitor.window = window
    }

    IdleMonitor {
        id: idleMonitor
        // The shell's only idle monitor: widgets/LockScreen.qml auto-locks
        // the session when isIdle flips (600s = 10 min of no input).
        timeout: 600
        enabled: true
    }

    IdleInhibitor {
        id: idleInhibitor
        window: null
        enabled: false
    }

}
