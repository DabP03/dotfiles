import QtQuick
import QtQuick.Layouts
import Quickshell

import "../config/"
import "../services/"
import "../widgets/"

// "Applications" section of the audio popup: heading + scrolling list of
// MixerGroup, one per app in Audio.groupedSinks.
//
// Collapse state lives here (keyed by app name) so groups keep their state
// when Audio.groupedSinks is rebuilt after a stream appears or disappears.
Item {
    id: root

    property var collapsed: ({})
    property bool animateGroups: true

    // Normalized copy of Audio.groupedSinks. `key` is the stable identity used by
    // the ScriptModel below, so a rebuilt array doesn't recreate the delegates.
    readonly property var groups: {
        const out = [];
        for (const g of Audio.groupedSinks) {
            if (!g.nodes || g.nodes.length === 0)
                continue;
            out.push({
                key: g.appName || ("node-" + g.nodes[0].id),
                appName: g.appName || "Unknown",
                nodes: g.nodes
            });
        }
        return out;
    }

    readonly property int streamCount: {
        let c = 0;
        for (const g of groups)
            c += g.nodes.length;
        return c;
    }

    function groupByKey(key) {
        for (const g of groups) {
            if (g.key === key)
                return g;
        }
        return null;
    }

    // Height this section wants when nothing needs scrolling.
    readonly property real wantedHeight: header.implicitHeight + 8 + list.contentHeight

    function toggleGroup(name) {
        const c = Object.assign({}, collapsed);
        c[name] = !c[name];
        collapsed = c;
    }

    RowLayout {
        id: header
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            leftMargin: 2
            rightMargin: 2
        }

        Text {
            Layout.fillWidth: true
            text: qsTr("Applications")
            color: Colors.subtext0
            font.family: Options.font.family
            font.pixelSize: Options.font.size - 1
            font.bold: true
        }

        Text {
            text: root.streamCount === 1 ? qsTr("%1 stream").arg(root.streamCount) : qsTr("%1 streams").arg(root.streamCount)
            color: Colors.subtext0
            font.family: Options.font.family
            font.pixelSize: 12
        }
    }

    ListView {
        id: list
        anchors {
            top: header.bottom
            topMargin: 8
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }
        clip: true
        spacing: 2
        boundsBehavior: Flickable.StopAtBounds
        // Exact contentHeight only matters up to the consumer's 280 px cap
        // (see AudioComp.shownHeight). Keeping a few hundred px of delegates
        // around the viewport covers that without building the whole list.
        cacheBuffer: 600
        model: ScriptModel {
            values: root.groups
            objectProp: "key"
        }

        delegate: MixerGroup {
            required property var modelData
            // Always read the live entry: the model keeps the delegate when the key
            // matches, but its modelData may be the older object.
            readonly property var live: root.groupByKey(modelData.key)

            width: ListView.view.width
            appName: live ? live.appName : modelData.appName
            nodes: live ? live.nodes : modelData.nodes
            animated: root.animateGroups
            expanded: !root.collapsed[modelData.key]
            onToggleRequested: root.toggleGroup(modelData.key)
        }
    }
}
