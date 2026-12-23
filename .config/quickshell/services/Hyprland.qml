pragma Singleton

import Quickshell
import Quickshell.Hyprland
import QtQuick
import Quickshell.Io

Singleton {
    id: root

    readonly property var toplevels: Hyprland.toplevels
    readonly property var workspaces: Hyprland.workspaces
    readonly property var monitors: Hyprland.monitors

    // Hyprland signals "nothing is focused" (e.g. after switching to an empty
    // workspace) with an empty `activewindowv2` address. Quickshell 0.3.2
    // fails to parse that event and leaves Hyprland.activeToplevel pointing at
    // the previously focused window, so track the empty case ourselves.
    property bool activeWindowPresent: true
    readonly property HyprlandToplevel activeToplevel: root.activeWindowPresent ? Hyprland.activeToplevel : null
    readonly property HyprlandWorkspace focusedWorkspace: Hyprland.focusedWorkspace
    readonly property HyprlandMonitor focusedMonitor: Hyprland.focusedMonitor
    readonly property int activeWsId: focusedWorkspace?.id ?? 1
    property list<int> workspacesWindows: []

    // Only workspaces that actually have windows; Workspace.qml colours
    // tiles from this, so listing every workspace id made every tile
    // look "filled".
    readonly property var filledWsIds: {
        const out = [];
        for (const ws of workspaces.values) {
            if (ws.toplevels && ws.toplevels.values.length > 0)
                out.push(ws.id);
        }
        return out;
    }


    function dispatch(request: string): void {
        Hyprland.dispatch(request);
    }

    function refreshToplevels(): void {
        Hyprland.refreshToplevels();
    }

    Connections {
        target: Hyprland

        function onRawEvent(event: HyprlandEvent): void {
            if (event.name === "activewindowv2") {
                const address = event.data.trim();
                root.activeWindowPresent = address !== "" && address !== "0x0";
                return;
            }

            if (event.name.endsWith("v2"))
                return;

            // Coalesce bursts of raw events: only start `hyprctl` when it
            // is not already running, instead of spawning one per event.
            if (!getWindowsNum.running)
                getWindowsNum.running = true;
            if (event.name.includes("mon"))
                Hyprland.refreshMonitors();
            else if (event.name.includes("workspace"))
                Hyprland.refreshWorkspaces();
            else
                Hyprland.refreshToplevels();
        }
    }

    Process {
        id: getWindowsNum
        command: ["hyprctl", "monitors", "-j"]
        stdout: StdioCollector {
            onStreamFinished: () => {
                let out;
                try {
                    out = JSON.parse(this.text);
                } catch (e) {
                    return;
                }
                if (!Array.isArray(out))
                    return;
                let newMap = []
                for (let i = 0; i < out.length; i++) {
                    const wsId = out[i]?.activeWorkspace?.id;
                    if (wsId !== undefined)
                        newMap[out[i].id] = wsId  // monitorId → wsId
                }
                root.workspacesWindows = newMap  // triggers reactive update
            }
        }
    }
}
