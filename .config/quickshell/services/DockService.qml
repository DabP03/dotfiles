pragma Singleton

import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

import "../config/"
import "../services/"

// State behind the dock: which apps are pinned, how running windows group into
// app items, and the small actions the UI needs (launch, activate, pin, close).
//
// The model is rebuilt from ToplevelManager whenever a window appears or goes
// away, but only reads `appId` from each toplevel. Titles and `activated` are
// read by the delegates, so a browser tab change does not rebuild the dock.
Singleton {
    id: root

    // Desktop entry ids, in display order. Loaded from the state file when one
    // exists; this list is the first-run default.
    readonly property var defaultPinnedIds: [
        "zen",
        "com.mitchellh.ghostty",
        "org.kde.dolphin",
        "spotify",
        "equibop",
        "steam"
    ]

    property var pinnedIds: defaultPinnedIds.slice()

    readonly property string style: Options.dockStyle

    // appIds in first-seen order, so unpinned apps keep their place when one
    // closes and another opens.
    property var seenOrder: []

    // Bumped when a launch deadline expires so `isLaunching` bindings update.
    property int launchTick: 0
    property var launchDeadlines: ({})

    readonly property var startupClassMap: {
        const map = {};
        const entries = DesktopEntries.applications.values;
        for (let i = 0; i < entries.length; i++) {
            const e = entries[i];
            if (e.startupClass)
                map[e.startupClass.toLowerCase()] = e;
        }
        return map;
    }

    readonly property var entryById: {
        const map = {};
        const entries = DesktopEntries.applications.values;
        for (let i = 0; i < entries.length; i++)
            map[entries[i].id] = entries[i];
        return map;
    }

    // heuristicLookup results, keyed by lower-cased appId. Only misses
    // (not startupClass hits) are cached; a desktop entry changing under
    // us is rare and the startupClassMap check above stays authoritative.
    property var entryCache: ({})

    function entryForAppId(appId) {
        if (!appId)
            return null;
        const key = String(appId).toLowerCase();
        if (root.startupClassMap[key])
            return root.startupClassMap[key];
        if (key in root.entryCache)
            return root.entryCache[key];
        const entry = DesktopEntries.heuristicLookup(String(appId));
        root.entryCache[key] = entry;
        return entry;
    }

    // Groups of running windows, keyed by lower-cased appId. Reading only
    // appId here is deliberate: it keeps title changes out of the model.
    readonly property var grouped: {
        const map = {};
        const order = [];
        const values = ToplevelManager.toplevels.values;

        for (let i = 0; i < values.length; i++) {
            const t = values[i];
            const appId = String(t.appId || "");
            if (appId === "")
                continue;

            const key = appId.toLowerCase();
            let group = map[key];
            if (!group) {
                const entry = root.entryForAppId(appId);
                group = {
                    key: key,
                    appId: appId,
                    entry: entry,
                    entryId: entry ? entry.id : appId,
                    windows: []
                };
                map[key] = group;
                order.push(key);
            }
            group.windows.push(t);
        }

        return { map: map, order: order };
    }

    // Pinned entries first, then a separator, then running apps that are not
    // pinned. Every item has a stable `key` for ScriptModel.
    readonly property var items: {
        const grouped = root.grouped;
        const pinned = root.pinnedIds;
        const out = [];

        // Single pass over the running groups: resolve each group to at
        // most one pinned id (by entryId or appId) and collect its
        // windows once, instead of rescanning all groups per pinned entry.
        const pinnedByKey = {};
        for (let i = 0; i < pinned.length; i++)
            pinnedByKey[String(pinned[i]).toLowerCase()] = true;
        const pinnedWindows = {};
        for (let i = 0; i < grouped.order.length; i++) {
            const group = grouped.map[grouped.order[i]];
            if (!group || group.windows.length === 0)
                continue;
            const match = pinnedByKey[group.entryId.toLowerCase()]
                ? group.entryId.toLowerCase()
                : pinnedByKey[group.appId.toLowerCase()] ? group.appId.toLowerCase() : null;
            if (match) {
                if (!pinnedWindows[match])
                    pinnedWindows[match] = [];
                for (let j = 0; j < group.windows.length; j++)
                    pinnedWindows[match].push(group.windows[j]);
            }
        }

        for (let i = 0; i < pinned.length; i++) {
            const id = String(pinned[i]);
            const entry = root.entryById[id] || null;
            out.push({
                key: "pin:" + id,
                entryId: entry ? entry.id : id,
                appId: entry && entry.startupClass ? entry.startupClass : id,
                name: entry ? entry.name : id,
                icon: entry ? entry.icon : "",
                entry: entry,
                pinned: true,
                windows: pinnedWindows[id.toLowerCase()] || []
            });
        }
        const pinnedIds = pinnedByKey;

        const unpinned = [];
        for (let i = 0; i < grouped.order.length; i++) {
            const group = grouped.map[grouped.order[i]];
            if (!group || group.windows.length === 0)
                continue;
            if (pinnedIds[group.entryId.toLowerCase()] || pinnedIds[group.appId.toLowerCase()])
                continue;
            unpinned.push(group);
        }

        const seen = {};
        for (let i = 0; i < root.seenOrder.length; i++)
            seen[root.seenOrder[i]] = i;
        unpinned.sort((a, b) => {
            const ai = seen[a.appId.toLowerCase()];
            const bi = seen[b.appId.toLowerCase()];
            return (ai === undefined ? Number.MAX_SAFE_INTEGER : ai)
                - (bi === undefined ? Number.MAX_SAFE_INTEGER : bi);
        });

        if (unpinned.length > 0) {
            out.push({ key: "__separator__", separator: true });
            for (let i = 0; i < unpinned.length; i++) {
                const group = unpinned[i];
                const entry = group.entry;
                out.push({
                    key: "app:" + group.key,
                    entryId: group.entryId,
                    appId: group.appId,
                    name: entry ? entry.name : group.appId,
                    icon: entry ? entry.icon : "",
                    entry: entry,
                    pinned: false,
                    windows: group.windows
                });
            }
        }

        return out;
    }

    // Built once per `items` rebuild, so delegates look up their live
    // item in O(1) instead of scanning the whole list per delegate.
    readonly property var itemsByKey: {
        const m = {};
        for (const item of root.items)
            m[item.key] = item;
        return m;
    }

    function itemByKey(key) {
        return root.itemsByKey[key] ?? null;
    }

    function isActive(item) {
        if (!item || !item.windows)
            return false;
        for (let i = 0; i < item.windows.length; i++) {
            if (item.windows[i].activated)
                return true;
        }
        return false;
    }

    function activeWindowIndex(item) {
        if (!item || !item.windows)
            return -1;
        let found = -1;
        for (let i = 0; i < item.windows.length; i++) {
            if (item.windows[i].activated) {
                found = i;
                break;
            }
        }
        if (found > 2)
            return 2;
        return found;
    }

    function noteApp(appId) {
        if (!appId)
            return;
        const key = String(appId).toLowerCase();
        if (root.seenOrder.indexOf(key) !== -1)
            return;
        const order = root.seenOrder.slice();
        order.push(key);
        root.seenOrder = order;
    }

    function launch(item) {
        if (!item || !item.entry)
            return;
        item.entry.execute();
        const deadlines = Object.assign({}, root.launchDeadlines);
        deadlines[item.key] = Date.now() + 10000;
        root.launchDeadlines = deadlines;
        root.launchTick++;
    }

    function isLaunching(item) {
        // Reading launchTick keeps bindings alive while the timer runs.
        root.launchTick;
        if (!item || !item.key)
            return false;
        if (item.windows && item.windows.length > 0)
            return false;
        const deadline = root.launchDeadlines[item.key];
        return deadline !== undefined && Date.now() < deadline;
    }

    function activate(item) {
        if (!item || !item.windows || item.windows.length === 0)
            return;

        let target = null;
        for (let i = 0; i < item.windows.length; i++) {
            if (!item.windows[i].minimized) {
                target = item.windows[i];
                break;
            }
        }
        if (!target)
            target = item.windows[0];

        if (target.minimized)
            target.minimized = false;
        target.activate();
    }

    function closeAll(item) {
        if (!item || !item.windows)
            return;
        const copy = item.windows.slice();
        for (let i = 0; i < copy.length; i++)
            copy[i].close();
    }

    function togglePin(item) {
        if (!item || item.separator)
            return;

        const ids = root.pinnedIds.slice();
        const id = String(item.entryId);
        let index = -1;
        for (let i = 0; i < ids.length; i++) {
            if (String(ids[i]).toLowerCase() === id.toLowerCase()) {
                index = i;
                break;
            }
        }

        if (index >= 0)
            ids.splice(index, 1);
        else
            ids.push(id);
        root.pinnedIds = ids;
        root.saveStore();
    }

    // Reorder the pinned list, moving the entry at `fromIndex` to `toIndex`.
    // Indices are positions in `pinnedIds` (and, since pinned items come first
    // in `items`, also positions among the pinned dock tiles).
    function movePinned(fromIndex, toIndex) {
        const ids = root.pinnedIds.slice();
        if (fromIndex < 0 || fromIndex >= ids.length)
            return;
        const to = Math.max(0, Math.min(ids.length - 1, toIndex));
        if (fromIndex === to)
            return;
        const moved = ids.splice(fromIndex, 1)[0];
        ids.splice(to, 0, moved);
        root.pinnedIds = ids;
        root.saveStore();
    }

    // Count notifications whose desktop entry belongs to this item.
    function badgeCount(item) {
        if (!item || !item.entryId)
            return 0;
        const entryId = String(item.entryId).toLowerCase();
        const appId = String(item.appId || "").toLowerCase();
        let count = 0;
        const tracked = NotificationService.tracked.values;
        for (let i = 0; i < tracked.length; i++) {
            const de = String(tracked[i].desktopEntry || "").toLowerCase();
            if (de !== "" && (de === entryId || de === appId))
                count++;
        }
        return count;
    }

    function pruneLaunches() {
        const now = Date.now();
        const current = root.launchDeadlines;
        const next = {};
        let changed = false;
        for (const key in current) {
            if (current[key] > now)
                next[key] = current[key];
            else
                changed = true;
        }
        if (changed)
            root.launchDeadlines = next;
    }

    // Pinned ids live in the shell's state directory so they survive restarts.
    FileView {
        id: pinnedStore

        path: Quickshell.statePath("dock.json")
        printErrors: false
        watchChanges: true

        onLoaded: root.loadStore()
        onFileChanged: pinnedStore.reload()
    }

    function loadStore() {
        const text = pinnedStore.text();
        if (!text)
            return;

        let data;
        try {
            data = JSON.parse(text);
        } catch (e) {
            return;
        }

        const ids = Array.isArray(data)
            ? data
            : (data && Array.isArray(data.pinned) ? data.pinned : null);
        if (!ids)
            return;

        const clean = [];
        for (let i = 0; i < ids.length; i++) {
            if (typeof ids[i] === "string" && ids[i] !== "")
                clean.push(ids[i]);
        }
        root.pinnedIds = clean;
    }

    function saveStore() {
        pinnedStore.setText(JSON.stringify({ pinned: root.pinnedIds }, null, 2));
    }

    Timer {
        interval: 500
        repeat: true
        running: root.launchDeadlines && Object.keys(root.launchDeadlines).length > 0
        onTriggered: {
            root.pruneLaunches();
            root.launchTick++;
        }
    }

    Connections {
        target: ToplevelManager.toplevels

        function onObjectInsertedPost(object, index) {
            root.noteApp(object.appId);
        }
    }

    Component.onCompleted: {
        const values = ToplevelManager.toplevels.values;
        for (let i = 0; i < values.length; i++)
            root.noteApp(values[i].appId);
    }
}
