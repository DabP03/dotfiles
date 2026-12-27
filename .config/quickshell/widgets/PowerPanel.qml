import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower

import "../config/"
import "../services/"

// Power widget popup content (see power-widget-mockup.html).
// Cards: status, power profile, brightness (laptop), battery history
// (laptop), CPU/GPU power. Laptop-only cards collapse on desktops, and a
// sensor card collapses when the hardware does not expose that sensor.
//
// Sizing contract with BarPopup, same as the old inline menu:
//   implicitWidth -> popup window width
//   fullHeight    -> popup body height
Rectangle {
    id: root

    readonly property real cardPadding: 12
    readonly property int cardRadius: 12
    readonly property int cardSpacing: 8

    implicitWidth: 360
    readonly property real fullHeight: column.implicitHeight + 2 * Options.margin.outer

    color: Colors.base
    radius: Options.radius
    border.color: Colors.peach
    border.width: Options.borderWidth
    topLeftRadius: 0
    topRightRadius: 0

    // Covers the bar's bottom stroke where the popup overlaps it (see BarPopup).
    Rectangle {
        width: parent.width - Options.borderWidth * 2
        height: Options.borderWidth
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        color: Colors.base
    }

    // Profile tile data (mockup: .prof / DESC)
    readonly property var profileTiles: [
        { profile: PowerProfile.PowerSaver, accent: Colors.green, icon: "nest_eco_leaf", label: qsTr("Power saver"),
          desc: qsTr("Power saver — longest battery") },
        { profile: PowerProfile.Balanced, accent: Colors.blue, icon: "sliders", label: qsTr("Balanced"),
          desc: qsTr("Balanced — standard performance") },
        { profile: PowerProfile.Performance, accent: Colors.peach, icon: "bolt", label: qsTr("Performance"),
          desc: qsTr("Performance — max speed") }
    ]

    // One of the three profile tiles; the selected one carries its accent.
    component ProfileTile: Rectangle {
        id: tile
        required property int profile
        required property color accent
        required property string icon
        required property string label

        readonly property bool selected: Power.profile === profile
        readonly property color fg: selected ? Colors.crust
            : (tileMouse.containsMouse ? Colors.text : Colors.subtext0)

        implicitHeight: tileCol.implicitHeight + 20
        radius: root.cardRadius
        color: selected ? accent : (tileMouse.containsMouse ? Colors.surface1 : Colors.base)

        Behavior on color {
            ColorAnimation { duration: Motion.state; easing.type: Motion.arrive }
        }

        ColumnLayout {
            id: tileCol
            anchors.centerIn: parent
            spacing: 4

            Icon {
                Layout.alignment: Qt.AlignHCenter
                text: tile.icon
                fill: tile.icon === "bolt" ? 1 : 0
                color: tile.fg
                font.pixelSize: 20
                font.family: Options.font.iconFamily
            }
            Text {
                Layout.alignment: Qt.AlignHCenter
                color: tile.fg
                font.pixelSize: 12
                font.family: Options.font.family
                text: tile.label
            }
        }

        MouseArea {
            id: tileMouse
            activeFocusOnTab: true
            Accessible.role: Accessible.Button
            Accessible.name: tile.label
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (!tile.selected)
                    PowerProfiles.profile = tile.profile;
            }
        }
    }

    // One segment of the Charge/Power toggle (mockup: .seg button).
    component SegButton: Rectangle {
        id: seg
        required property string label
        property bool active: false
        signal clicked()

        implicitWidth: segText.implicitWidth + 20
        implicitHeight: 20
        radius: height / 2
        color: seg.active ? Colors.surface0
            : (segMouse.containsMouse ? Colors.surface1 : "transparent")

        Behavior on color {
            ColorAnimation { duration: Motion.micro; easing.type: Motion.arrive }
        }

        Text {
            id: segText
            anchors.centerIn: parent
            color: seg.active || segMouse.containsMouse ? Colors.text : Colors.subtext0
            font.pixelSize: 12
            font.family: Options.font.family
            text: seg.label
        }

        MouseArea {
            id: segMouse
            activeFocusOnTab: true
            Accessible.role: Accessible.Button
            Accessible.name: seg.label
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: seg.clicked()
        }
    }

    ColumnLayout {
        id: column
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            topMargin: Options.margin.outer
            leftMargin: Options.margin.outer
            rightMargin: Options.margin.outer
        }
        spacing: root.cardSpacing

        // ---- status ----
        Rectangle {
            id: statusCard
            Layout.fillWidth: true
            implicitHeight: statusRow.implicitHeight + 2 * root.cardPadding
            radius: root.cardRadius
            color: Colors.mantle

            RowLayout {
                id: statusRow
                anchors.fill: parent
                anchors.margins: root.cardPadding
                spacing: 10

                // battery drawing (laptop)
                Item {
                    visible: Power.isLaptopBattery
                    implicitWidth: 56
                    implicitHeight: 30

                    Rectangle {   // frame
                        x: 1; y: 1.5; width: 48; height: 27
                        radius: 8
                        color: "transparent"
                        border.color: Colors.surface2
                        border.width: 2
                    }
                    Rectangle {   // nub
                        x: 51; y: 10; width: 4; height: 10
                        radius: 2
                        color: Colors.surface2
                    }
                    Rectangle {   // level
                        x: 5; y: 5.5; height: 19
                        width: Math.max(2, 40 * Power.percentage)
                        radius: 5
                        color: Power.percentage <= 0.2 ? Colors.red : Colors.green
                        Behavior on width {
                            NumberAnimation { duration: Motion.state; easing.type: Motion.arrive }
                        }
                    }
                    Icon {        // charging bolt
                        visible: Power.charging
                        anchors.centerIn: parent
                        text: "bolt"
                        fill: 1
                        color: Colors.crust
                        font.pixelSize: 20
                        font.family: Options.font.iconFamily
                    }
                }

                // plug tile (desktop)
                Rectangle {
                    visible: !Power.isLaptopBattery
                    implicitWidth: 40
                    implicitHeight: 40
                    radius: root.cardRadius
                    color: Colors.base

                    Icon {
                        anchors.centerIn: parent
                        text: "plug_connect"
                        fill: 0
                        color: Colors.green
                        font.pixelSize: 22
                        font.family: Options.font.iconFamily
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    Text {
                        color: Colors.text
                        font.pixelSize: 24
                        font.family: Options.font.family
                        font.bold: true
                        text: Power.isLaptopBattery ? Math.round(Power.percentage * 100) + "%" : qsTr("AC power")
                    }
                    Text {
                        Layout.fillWidth: true
                        color: Colors.subtext0
                        font.pixelSize: 12
                        font.family: Options.font.family
                        text: Power.statusText
                        elide: Text.ElideRight
                    }
                }

                Rectangle {   // source pill
                    implicitWidth: sourcePillText.implicitWidth + 20
                    implicitHeight: sourcePillText.implicitHeight + 8
                    radius: height / 2
                    color: Colors.base

                    Text {
                        id: sourcePillText
                        anchors.centerIn: parent
                        color: Power.charging ? Colors.green : Colors.subtext0
                        font.pixelSize: 12
                        font.family: Options.font.family
                        text: Power.sourceText
                    }
                }
            }
        }

        // ---- power profile ----
        Rectangle {
            id: profileCard
            Layout.fillWidth: true
            implicitHeight: profileCol.implicitHeight + 2 * root.cardPadding
            radius: root.cardRadius
            color: Colors.mantle

            ColumnLayout {
                id: profileCol
                anchors.fill: parent
                anchors.margins: root.cardPadding
                spacing: 0

                Text {
                    color: Colors.subtext0
                    font.pixelSize: 13
                    font.family: Options.font.family
                    font.bold: true
                    text: qsTr("Power profile")
                }

                RowLayout {
                    Layout.topMargin: 10
                    Layout.fillWidth: true
                    spacing: 6

                    ProfileTile {
                        Layout.fillWidth: true
                        profile: PowerProfile.PowerSaver
                        accent: Colors.green
                        icon: "nest_eco_leaf"
                        label: qsTr("Power saver")
                    }
                    ProfileTile {
                        Layout.fillWidth: true
                        profile: PowerProfile.Balanced
                        accent: Colors.blue
                        icon: "sliders"
                        label: qsTr("Balanced")
                    }
                    ProfileTile {
                        Layout.fillWidth: true
                        profile: PowerProfile.Performance
                        accent: Colors.peach
                        icon: "bolt"
                        label: qsTr("Performance")
                    }
                }

                Text {
                    Layout.topMargin: 10
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    color: Colors.subtext0
                    font.pixelSize: 12
                    font.family: Options.font.family
                    text: {
                        const t = root.profileTiles.find(t => t.profile === Power.profile);
                        return t ? t.desc : "";
                    }
                }
            }
        }

        // ---- brightness (laptop only) ----
        Rectangle {
            id: brightnessCard
            visible: Power.isLaptopBattery && Power.hasBrightness
            Layout.fillWidth: true
            implicitHeight: brightnessCol.implicitHeight + 2 * root.cardPadding
            radius: root.cardRadius
            color: Colors.mantle

            ColumnLayout {
                id: brightnessCol
                anchors.fill: parent
                anchors.margins: root.cardPadding
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Icon {
                        text: "wb_sunny"
                        fill: 0
                        color: Colors.yellow
                        font.pixelSize: 18
                        font.family: Options.font.iconFamily
                    }
                    Text {
                        Layout.fillWidth: true
                        color: Colors.subtext0
                        font.pixelSize: 13
                        font.family: Options.font.family
                        font.bold: true
                        text: qsTr("Brightness")
                    }
                    Text {
                        color: Colors.text
                        font.pixelSize: 12
                        font.family: Options.font.family
                        font.bold: true
                        text: Math.round(brightnessSlider.value) + "%"
                    }
                }

                Item {
                    id: brightnessSlider
                    Layout.fillWidth: true
                    implicitHeight: 22

                    // Local value while dragging; the file read catches up
                    // after the write lands.
                    property real dragValue: -1
                    readonly property real value: dragValue >= 0 ? dragValue : Power.brightnessPercent

                    function pressAt(x: real) {
                        dragValue = Math.max(1, Math.min(100, Math.round(x / brightnessSlider.width * 100)));
                    }

                    Rectangle {   // track
                        anchors.verticalCenter: parent.verticalCenter
                        width: brightnessSlider.width
                        height: 6
                        radius: 3
                        color: Colors.surface1
                    }
                    Rectangle {   // fill
                        anchors.verticalCenter: parent.verticalCenter
                        width: brightnessSlider.value / 100 * brightnessSlider.width
                        height: 6
                        radius: 3
                        color: Colors.yellow
                    }
                    Rectangle {   // thumb
                        width: 14; height: 14
                        radius: 7
                        anchors.verticalCenter: parent.verticalCenter
                        x: Math.max(0, Math.min(brightnessSlider.width - 14,
                                                brightnessSlider.value / 100 * brightnessSlider.width - 7))
                        color: Colors.text
                    }

                    MouseArea {
                        anchors.fill: parent
                        onPressed: (mouse) => brightnessSlider.pressAt(mouse.x)
                        onPositionChanged: (mouse) => {
                            if (pressed)
                                brightnessSlider.pressAt(mouse.x);
                        }
                        onReleased: {
                            Power.setBrightness(brightnessSlider.value);
                            brightnessSlider.dragValue = -1;
                        }
                        onCanceled: brightnessSlider.dragValue = -1
                    }
                }
            }
        }

        // ---- battery history (laptop only) ----
        Rectangle {
            id: historyCard
            visible: Power.isLaptopBattery
            Layout.fillWidth: true
            implicitHeight: historyCol.implicitHeight + 2 * root.cardPadding
            radius: root.cardRadius
            color: Colors.mantle

            property string series: "charge"   // "charge" | "power"

            // Fixed 24 W floor like the mockup, grown in 12 W steps when a
            // spike would otherwise clip.
            readonly property real powerYMax: {
                let m = 24;
                for (const v of Power.powerHistory)
                    m = Math.max(m, v);
                return Math.ceil(m / 12) * 12;
            }

            ColumnLayout {
                id: historyCol
                anchors.fill: parent
                anchors.margins: root.cardPadding
                spacing: 0

                RowLayout {   // plot head
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        Layout.fillWidth: true
                        color: Colors.subtext0
                        font.pixelSize: 13
                        font.family: Options.font.family
                        font.bold: true
                        text: qsTr("Battery history")
                    }

                    Rectangle {   // segmented toggle
                        implicitWidth: segRow.implicitWidth + 6
                        implicitHeight: 26
                        radius: height / 2
                        color: Colors.base

                        RowLayout {
                            id: segRow
                            anchors.centerIn: parent
                            spacing: 2

                            SegButton {
                                label: qsTr("Charge")
                                active: historyCard.series === "charge"
                                onClicked: historyCard.series = "charge"
                            }
                            SegButton {
                                label: qsTr("Power")
                                active: historyCard.series === "power"
                                onClicked: historyCard.series = "power"
                            }
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: 10
                    spacing: 2

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Item {   // y labels
                            Layout.preferredWidth: 34
                            Layout.fillHeight: true

                            Text {
                                anchors.top: parent.top
                                anchors.right: parent.right
                                color: Colors.subtext0
                                font.pixelSize: 11
                                font.family: Options.font.family
                                text: historyCard.series === "charge" ? "100%"
                                    : Math.round(historyCard.powerYMax) + " W"
                            }
                            Text {
                                anchors.centerIn: parent
                                anchors.right: parent.right
                                color: Colors.subtext0
                                font.pixelSize: 11
                                font.family: Options.font.family
                                text: historyCard.series === "charge" ? "50%"
                                    : Math.round(historyCard.powerYMax / 2) + " W"
                            }
                            Text {
                                anchors.bottom: parent.bottom
                                anchors.right: parent.right
                                color: Colors.subtext0
                                font.pixelSize: 11
                                font.family: Options.font.family
                                text: "0" + (historyCard.series === "power" ? " W" : "%")
                            }
                        }

                        Item {   // chart box
                            Layout.fillWidth: true
                            Layout.preferredHeight: 96

                            LineChart {
                                anchors.fill: parent
                                data: historyCard.series === "charge" ? Power.batteryHistory : Power.powerHistory
                                yMin: 0
                                yMax: historyCard.series === "charge" ? 100 : historyCard.powerYMax
                                lineColor: historyCard.series === "charge" ? Colors.green : Colors.peach
                                fillOpacity: historyCard.series === "charge" ? 0.16 : 0.14
                                showGrid: true
                                showDot: true
                            }
                        }
                    }

                    RowLayout {   // x labels, aligned with the chart box
                        Layout.fillWidth: true
                        spacing: 6

                        Item { Layout.preferredWidth: 34 }

                        Item {
                            Layout.fillWidth: true
                            implicitHeight: 14

                            Text {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                color: Colors.subtext0
                                font.pixelSize: 11
                                font.family: Options.font.family
                                text: qsTr("6 h ago")
                            }
                            Text {
                                anchors.centerIn: parent
                                color: Colors.subtext0
                                font.pixelSize: 11
                                font.family: Options.font.family
                                text: qsTr("3 h")
                            }
                            Text {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                color: Colors.subtext0
                                font.pixelSize: 11
                                font.family: Options.font.family
                                text: qsTr("now")
                            }
                        }
                    }
                }
            }
        }

        // ---- cpu / gpu power ----
        RowLayout {
            visible: Power.hasCpuPower || Power.hasGpuPower
            Layout.fillWidth: true
            spacing: root.cardSpacing

            // CPU card
            Rectangle {
                visible: Power.hasCpuPower
                Layout.fillWidth: true
                implicitHeight: cpuCol.implicitHeight + 2 * root.cardPadding
                radius: root.cardRadius
                color: Colors.mantle

                ColumnLayout {
                    id: cpuCol
                    anchors.fill: parent
                    anchors.margins: root.cardPadding
                    spacing: 0

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Text {
                            Layout.fillWidth: true
                            color: Colors.subtext0
                            font.pixelSize: 13
                            font.family: Options.font.family
                            font.bold: true
                            text: qsTr("CPU power")
                        }
                        Text {
                            color: Colors.text
                            font.pixelSize: 16
                            font.family: Options.font.family
                            font.bold: true
                            text: Power.cpuWatts < 0 ? "—"
                                : (Power.cpuWatts < 10 ? Power.cpuWatts.toFixed(1) : Math.round(Power.cpuWatts)) + " W"
                        }
                    }

                    LineChart {
                        Layout.fillWidth: true
                        Layout.topMargin: 8
                        implicitHeight: 40
                        data: Power.cpuSpark
                        yMin: 0
                        yMax: Math.max(20, Math.ceil(Power.cpuDecayingPeak / 10) * 10 + 5)
                        lineColor: Colors.blue
                        lineWidth: 1.8
                    }

                    Text {
                        Layout.topMargin: 6
                        color: Colors.subtext0
                        font.pixelSize: 11
                        font.family: Options.font.family
                        text: Power.cpuDecayingPeak >= 0 ? qsTr("peak %1 W").arg(Math.round(Power.cpuDecayingPeak)) : ""
                    }
                }
            }

            // GPU card
            Rectangle {
                visible: Power.hasGpuPower
                Layout.fillWidth: true
                implicitHeight: gpuCol.implicitHeight + 2 * root.cardPadding
                radius: root.cardRadius
                color: Colors.mantle

                ColumnLayout {
                    id: gpuCol
                    anchors.fill: parent
                    anchors.margins: root.cardPadding
                    spacing: 0

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Text {
                            Layout.fillWidth: true
                            color: Colors.subtext0
                            font.pixelSize: 13
                            font.family: Options.font.family
                            font.bold: true
                            text: qsTr("GPU power")
                        }
                        Text {
                            color: Colors.text
                            font.pixelSize: 16
                            font.family: Options.font.family
                            font.bold: true
                            text: Power.gpuWatts < 0 ? "—"
                                : (Power.gpuWatts < 10 ? Power.gpuWatts.toFixed(1) : Math.round(Power.gpuWatts)) + " W"
                        }
                    }

                    LineChart {
                        Layout.fillWidth: true
                        Layout.topMargin: 8
                        implicitHeight: 40
                        data: Power.gpuSpark
                        yMin: 0
                        yMax: Math.max(20, Math.ceil(Power.gpuDecayingPeak / 10) * 10 + 5)
                        lineColor: Colors.mauve
                        lineWidth: 1.8
                    }

                    Text {
                        Layout.topMargin: 6
                        color: Colors.subtext0
                        font.pixelSize: 11
                        font.family: Options.font.family
                        text: Power.gpuDecayingPeak >= 0 ? qsTr("peak %1 W").arg(Math.round(Power.gpuDecayingPeak)) : ""
                    }
                }
            }
        }

        // ---- cpu / gpu utilization ----
        RowLayout {
            Layout.fillWidth: true
            spacing: root.cardSpacing

            // CPU utilization card
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: cpuUtilCol.implicitHeight + 2 * root.cardPadding
                radius: root.cardRadius
                color: Colors.mantle

                ColumnLayout {
                    id: cpuUtilCol
                    anchors.fill: parent
                    anchors.margins: root.cardPadding
                    spacing: 0

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Text {
                            Layout.fillWidth: true
                            color: Colors.subtext0
                            font.pixelSize: 13
                            font.family: Options.font.family
                            font.bold: true
                            text: qsTr("CPU util")
                        }
                        Text {
                            color: Colors.text
                            font.pixelSize: 16
                            font.family: Options.font.family
                            font.bold: true
                            text: Power.cpuUtil < 0 ? "—" : Math.round(Power.cpuUtil) + " %"
                        }
                    }

                    LineChart {
                        Layout.fillWidth: true
                        Layout.topMargin: 8
                        implicitHeight: 40
                        data: Power.cpuUtilSpark
                        yMin: 0
                        yMax: 100
                        lineColor: Colors.green
                        lineWidth: 1.8
                    }
                }
            }

            // GPU utilization card
            Rectangle {
                visible: Power.hasGpuUtil
                Layout.fillWidth: true
                implicitHeight: gpuUtilCol.implicitHeight + 2 * root.cardPadding
                radius: root.cardRadius
                color: Colors.mantle

                ColumnLayout {
                    id: gpuUtilCol
                    anchors.fill: parent
                    anchors.margins: root.cardPadding
                    spacing: 0

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Text {
                            Layout.fillWidth: true
                            color: Colors.subtext0
                            font.pixelSize: 13
                            font.family: Options.font.family
                            font.bold: true
                            text: qsTr("GPU util")
                        }
                        Text {
                            color: Colors.text
                            font.pixelSize: 16
                            font.family: Options.font.family
                            font.bold: true
                            text: Power.gpuUtil < 0 ? "—" : Math.round(Power.gpuUtil) + " %"
                        }
                    }

                    LineChart {
                        Layout.fillWidth: true
                        Layout.topMargin: 8
                        implicitHeight: 40
                        data: Power.gpuUtilSpark
                        yMin: 0
                        yMax: 100
                        lineColor: Colors.peach
                        lineWidth: 1.8
                    }
                }
            }
        }
    }

    // Resync the brightness slider if an external tool moved it while the
    // panel was closed (inotify on sysfs is not guaranteed). The power
    // sampler runs only while this panel exists, so acquire/release here.
    Component.onCompleted: {
        Power.refreshBrightness();
        Power.acquireSampler();
    }
    Component.onDestruction: Power.releaseSampler()
}