import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import "root:/services/"

// Lockscreen root: the session lock and the shared PAM session. Already
// instantiated from shell.qml; auto-lock rides the bar's single IdleMonitor
// (services/Idle.qml) — see the Connections block at the bottom.
Scope {
    id: root

    // One PAM session shared by every screen's surface.
    readonly property LockContext context: LockContext {}

    WlSessionLock {
        id: lock

        // Official pattern (quickshell-examples/lockscreen): the surface
        // object wraps a plain Item content anchored to fill it. The surface
        // type is not itself an Item — content anchored directly inside it
        // would resolve against a non-Item parent and collapse to 0x0.
        // Instantiated once per screen; all screens share root.context. If
        // this lock or the shell dies while locked, conformant compositors
        // keep the session locked and painted — the protocol doing its job.
        WlSessionLockSurface {
            LockSurface {
                anchors.fill: parent
                context: root.context
            }
        }
    }

    function lock(): void {
        if (lock.locked)
            return;
        root.context.reset();
        lock.locked = true;
    }

    function unlock(): void {
        lock.locked = false;
    }

    Connections {
        target: root.context

        function onUnlocked() {
            root.unlock();
        }
    }

    // Hyprland global shortcut; bind it with:
    //   bind = CTRL SHIFT, escape, global, quickshell:lockscreen
    GlobalShortcut {
        name: "lockscreen"
        description: qsTr("Lock the session")
        onPressed: root.lock()
    }

    // qs ipc call lock lock
    IpcHandler {
        target: "lock"

        function lock(): void {
            root.lock();
        }
    }

    // The bar's single IdleMonitor lives in services/Idle.qml — the only
    // ext-idle-notify-v1 client in this shell. Lock when the session goes
    // idle there, unless the dashboard's keep-awake inhibitor is on.
    Connections {
        target: Idle.monitor

        function onIsIdleChanged() {
            if (Idle.monitor.isIdle && !Idle.inhibitor.enabled)
                root.lock();
        }
    }
}
