## What the docs give you

- **Running windows:** `ToplevelManager` is a singleton that lists other applications' windows through the wlr foreign-toplevel protocol, and also gives the active toplevel. Hyprland supports that protocol.
- **Per-window controls:** each `Toplevel` has `appId`, `title`, `activated` and `minimized`. You can ask it to activate or close, but the compositor may ignore either request. It also has `setRectangle()`, which hints to the compositor where the window's visual representation is, so minimize animations can go to the dock icon.
- **App metadata:** `DesktopEntries` has `applications`, and `byId`, and `heuristicLookup`, which finds an entry more often than the exact-match `byId`.
- **Matching windows to apps:** `DesktopEntry` has `startupClass`, described as useful for matching running apps to desktop entries, plus `icon`, `actions` and an `execute()` function.

## Plan

### 0. Verify the data
Log `ToplevelManager.toplevels.values` as `appId` and `title`, with a few apps open. Check that your Hyprland session reports every window, including windows on other workspaces and minimized or special-workspace ones. Everything else depends on this.

### 1. `DockService` singleton
- **Pinned list:** start as a hard-coded array of desktop entry ids. Persistence across restarts comes later, probably with `FileView` and a small JSON file. I haven't read those docs. `PersistentProperties` only survives reloads, not restarts.
- **Grouping:** group toplevels by `appId`, and read only `appId` in that binding. If grouping also reads `title`, every browser tab change re-evaluates the whole dock.
- **App matching:** match each group to an entry by `startupClass` first, then by `heuristicLookup`, comparing case-insensitively. Unmatched windows get a plain entry with the `appId` as the name, and the same letter fallback as `AppTile`.
- **Items:** one per pinned id, then a separator, then running apps that aren't pinned. Each item has a stable `key` (entry id, or `appId` if unmatched) and resolves its current windows from the service by that key.
- **Stable keys matter.** Feed the dock through a `ScriptModel` with `objectProp: "key"`, the same lesson as the app mixer, so title changes and window churn don't recreate delegates.
- **Stable order:** remember the first-seen order of unpinned apps so they don't jump around.
- **Per-item state:** `windows`, `running`, `isActive` (any window `activated`), and a `launching` flag.

### 2. Dock window
- **Window per screen:** a `PanelWindow` per screen via `Variants`, loaded from `shell.qml` like the toasts. It anchors bottom only for floating, so it centers. For the docked style, anchor left, right and bottom.
- **Layer:** use a layer below overlay, so that fullscreen windows cover it as they should.
- **Headroom:** keep the window tall enough for magnified icons, with an input mask on just the dock row, as the toasts do. The empty area then doesn't block clicks.
- **Popovers:** the window list and context menu are a separate popup, like `BarPopup`. It needs to open upward, so I'd generalize `BarPopup`'s anchor edges, or make a `DockPopup`. Keep the `HyprlandFocusGrab` so a click outside closes it.
- **Docked style:** reserves space with `exclusiveZone` or `exclusionMode`, so windows don't go behind it. Floating reserves nothing.
- **Auto-hide:** slide the content down and leave a thin input strip (a few pixels) along the bottom edge to catch the cursor. A fully unmapped window can't detect the pointer.

### 3. Dock UI
- **Icon:** extend `AppTile` with a `size` property so it can draw 48px icons from `Quickshell.iconPath`, with the letter fallback. Everything else reuses what exists.
- **Indicators:** a row of up to three dots below the icon, with a wide accent pill for the active window.
- **Magnification:** one `HoverHandler` on the row gives the pointer x. Each icon computes its scale from its distance to that point, using the same Gaussian as the mockup. Use `transformOrigin: Item.Bottom` and a short `Behavior`. Scale doesn't change layout, matching the mockup. Disable it in docked mode.
- **Tooltip:** the app name above the icon, hidden while a popover is open.

### 4. Interactions
- **Click:** no windows launches via `entry.execute()`, with a bounce until a matching window appears. One window activates (and un-minimizes if needed). Several windows open the window list popover.
- **Window list:** title rows with a close button calling `toplevel.close()`. Thumbnails need a screencopy API, so use plain rows or a colored block at first.
- **Right-click menu:** the entry's `actions` replace my mock's "New window", since many apps expose new-window and private-window actions. Then Pin or Unpin and Close all windows.
- **Middle-click:** launch a new instance.
- **Optional:** call `setRectangle()` with the icon's rect so minimize animates into the dock.

### 5. Extras
- **Notification badge:** `Notification.desktopEntry` can be matched to an item id to show a count on the icon, using the `NotificationService` you already have.
- **Multi-monitor:** `Toplevel.screens` allows a "windows on this monitor only" option. Default to all windows.
- **Reorder:** drag a pinned tile horizontally to reorder. Neighbours slide one slot to open a gap, the dragged tile follows the pointer, and the new order is saved on drop. The model is only reordered once, after a short snap, so `ScriptModel` keeps the same delegates and nothing jumps.

## Build order
1. Log the toplevels.
2. `DockService` (grouping, pinned list, matching).
3. A static floating dock with icons and dots.
4. Click to launch and activate, plus tooltip.
5. The popup, window list and right-click menu.
6. Magnification.
7. Docked and auto-hide, with the exclusive zone and mask.
8. Badges and pin persistence.

## Pitfalls
- **Model churn:** the same `groupedSinks` problem, avoided by stable keys.
- **Resize loops:** don't size the window from animated content. Keep it at a fixed tall size.
- **Unmatched `appId`s:** some apps (Electron, Steam games) report an `appId` that doesn't match any desktop entry. Show them with the fallback instead of hiding them.
- **Ignored requests:** activate and close are only requests. Don't assume they succeeded.

I can start with step 0 and 1, the logging snippet and the `DockService`, if you want to begin.
