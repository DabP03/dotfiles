import Quickshell
import Quickshell.Services.Notifications
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

import "root:/config/"
import "root:/services/"
import "root:/widgets/"

// One screen's lock surface. WlSessionLock instantiates this per screen (see
// LockScreen.qml); every surface shares one LockContext, so typing on any
// monitor feeds the same PAM session.
//
// The visual language is the bar's: base cards with a 2px peach stroke (the
// popup/toast frame), the maroon→mauve gradient demoted from the clock chip,
// radius 16/8, BlexMono + Material Symbols Rounded, and Motion durations
// capped at 240ms.
Rectangle {
    id: root

    required property var context // LockContext

    // Crust, not transparent: the compositor draws nothing beneath a lock
    // surface, so this is the fallback if the wallpaper image fails.
    color: Colors.crust

    readonly property color frame: context.state === "error" ? Colors.red : Colors.peach

    readonly property string userName: Quickshell.env("USER") || "user"

    // Session actions, in the bar's button language.
    readonly property var actions: [
        { icon: "bedtime", label: qsTr("suspend"), cmd: ["systemctl", "suspend"] },
        { icon: "refresh", label: qsTr("reboot"), cmd: ["systemctl", "reboot"] },
        { icon: "power", label: qsTr("power off"), cmd: ["systemctl", "poweroff"] },
    ]
    // Two-step confirm for suspend/reboot/power-off: first click arms
    // the action, second click runs it.
    property string pendingAction: ""

    // ── wallpaper: painted by the surface itself; awww's own draw does not
    // survive the session lock (Hyprland shows black underneath). ──
    Image {
        anchors.fill: parent
        source: Wallpaper.current
        fillMode: Image.PreserveAspectCrop
        // Decode at the surface size, not at source resolution: a 4K
        // wallpaper would otherwise decode to ~33 MB on every lock.
        sourceSize.width: Math.max(1, Math.round(parent.width))
        sourceSize.height: Math.max(1, Math.round(parent.height))
        // Synchronous: one decode hitch at lock, cached afterwards — no
        // async-loader texture surprises under the lock surface.
        asynchronous: false
        Accessible.ignored: true

        Component.onCompleted: if (Wallpaper.current === "")
            Wallpaper.refresh()
    }

    // ── dim: one leaf with an alpha color, not opacity over a subtree ──
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(Colors.crust.r, Colors.crust.g, Colors.crust.b, 0.7) // 70% crust
        Accessible.ignored: true
    }

    // ── clock: this surface's own tick, minute precision like Time.qml ──
    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    // ── the card ──
    Rectangle {
        id: card
        // Centered by explicit bindings, not anchors.centerIn, so the shake
        // can move x without fighting (or breaking) an anchor binding.
        property real shakeX: 0
        x: (parent.width - width) / 2 + shakeX
        y: (parent.height - height) / 2
        width: 400
        implicitHeight: column.implicitHeight + 2 * (Options.margin.outer + Options.borderWidth)
        color: Colors.base
        radius: Options.radius
        border.width: Options.borderWidth
        border.color: root.frame

        Behavior on border.color {
            ColorAnimation { duration: Motion.state; easing.type: Motion.arrive }
        }

        ColumnLayout {
            id: column
            anchors.centerIn: parent
            width: parent.width - 2 * (Options.margin.outer + Options.borderWidth)
            spacing: 12

            // avatar: the clock chip's gradient, circular
            Item {
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: 72
                implicitHeight: 72

                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: Colors.maroon }
                        GradientStop { position: 1.0; color: Colors.mauve }
                    }
                    Accessible.ignored: true
                }

                Icon {
                    anchors.centerIn: parent
                    text: "lock"
                    font.pixelSize: 32
                    color: Colors.base
                }
            }

            // time + gradient underline
            Column {
                Layout.alignment: Qt.AlignHCenter
                spacing: 8

                Text {
                    text: Qt.formatDateTime(clock.date, "hh:mm")
                    font.family: Options.font.family
                    font.pixelSize: 84
                    font.bold: true
                    color: Colors.text
                }

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 200
                    height: 6
                    radius: 3
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: Colors.maroon }
                        GradientStop { position: 1.0; color: Colors.mauve }
                    }
                    Accessible.ignored: true
                }
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: clock.date.toLocaleDateString(Time.locale, "dddd · dd.MM.yyyy")
                font.family: Options.font.family
                font.pixelSize: 15
                font.bold: true
                color: Colors.subtext0
            }

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 6

                Icon {
                    text: "person"
                    font.pixelSize: 16
                    color: Colors.peach
                }

                Text {
                    text: root.userName
                    font.family: Options.font.family
                    font.pixelSize: 14
                    font.bold: true
                    color: Colors.text
                }
            }

            // password: mantle recess, overlay0 → peach → red border
            TextField {
                id: passInput
                Layout.fillWidth: true
                Layout.preferredHeight: 44
                echoMode: TextInput.Password
                color: Colors.text
                placeholderText: qsTr("password")
                placeholderTextColor: Colors.overlay0
                selectionColor: Colors.mauve
                selectedTextColor: Colors.base
                font.family: Options.font.family
                font.pixelSize: Options.font.size
                font.bold: true
                leftPadding: 14
                rightPadding: 44
                onAccepted: {
                    root.context.submit(text);
                    text = "";
                }
                onTextChanged: {
                    if (root.context.state === "error")
                        root.context.clearError();
                }
                Component.onCompleted: forceActiveFocus()

                background: Rectangle {
                    radius: Options.buttonRadius
                    color: Colors.mantle
                    border.width: Options.borderWidth
                    border.color: root.context.state === "error" ? Colors.red
                        : passInput.activeFocus ? Colors.peach
                        : Colors.overlay0

                    Behavior on border.color {
                        ColorAnimation { duration: Motion.state; easing.type: Motion.arrive }
                    }

                    // busy while PAM runs — the WifiNetworkList spinner
                    Icon {
                        id: spinner
                        visible: root.context.state === "checking"
                        anchors.right: parent.right
                        anchors.rightMargin: 13
                        anchors.verticalCenter: parent.verticalCenter
                        text: "progress_activity"
                        font.pixelSize: 20
                        color: Colors.mauve

                        RotationAnimator on rotation {
                            from: 0
                            to: 360
                            duration: Motion.spin
                            loops: Animation.Infinite
                            running: spinner.visible
                        }
                    }
                }
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                visible: root.context.state === "error"
                text: root.context.message !== "" ? root.context.message : qsTr("authentication failed")
                font.family: Options.font.family
                font.pixelSize: 13
                font.bold: true
                color: Colors.red
            }

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: Options.margin.inner

                Repeater {
                    model: root.actions

                    delegate: Rectangle {
                        required property var modelData

                        width: 44
                        height: 44
                        radius: Options.buttonRadius
                        color: ma.containsMouse ? Qt.lighter(Colors.surface0, 1.1) : Colors.surface0

                        Behavior on color {
                            ColorAnimation { duration: Motion.micro; easing.type: Motion.arrive }
                        }

                        Icon {
                            anchors.centerIn: parent
                            text: modelData.icon
                            font.pixelSize: 20
                            color: ma.containsMouse ? Colors.text : Colors.subtext0

                            Behavior on color {
                                ColorAnimation { duration: Motion.micro; easing.type: Motion.arrive }
                            }
                        }

                        MouseArea {
                            id: ma
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (root.pendingAction === modelData.label) {
                                    root.pendingAction = "";
                                    Quickshell.execDetached(modelData.cmd);
                                } else {
                                    root.pendingAction = modelData.label;
                                }
                            }
                        }

                        Accessible.role: Accessible.Button
                        Accessible.name: modelData.label
                    }
                }
            }
        }
    }

    // ── status chips, bottom-left: the bar's components shrunk down ──
    Row {
        anchors {
            left: parent.left
            bottom: parent.bottom
            margins: Options.margin.outer
        }
        spacing: Options.margin.inner

        Rectangle {
            visible: Power.isLaptopBattery
            implicitHeight: 34
            implicitWidth: batRow.implicitWidth + 20
            radius: Options.buttonRadius
            color: Colors.green

            Row {
                id: batRow
                anchors.centerIn: parent
                spacing: 6

                Icon {
                    text: Power.icon
                    font.pixelSize: 16
                    color: Colors.base
                }

                Text {
                    text: Math.round(Power.percentage * 100) + "%"
                    font.family: Options.font.family
                    font.pixelSize: 14
                    font.bold: true
                    color: Colors.base
                }
            }
        }

        Rectangle {
            implicitHeight: 34
            implicitWidth: 34
            radius: Options.buttonRadius
            color: Colors.sky

            Icon {
                anchors.centerIn: parent
                text: NetworkService.activeKind === "wired" ? "settings_ethernet"
                    : NetworkService.activeKind === "wifi" ? NetworkService.signalStrengthSymbol
                    : "wifi_off"
                font.pixelSize: 16
                color: Colors.base
            }
        }
    }

    // ── notifications, top-right: read-only newest-first preview ──
    // Not NotificationCard: its click fires the default action, which a lock
    // screen must never do. Same frame language though.
    Column {
        anchors {
            right: parent.right
            top: parent.top
            margins: Options.margin.outer
        }
        spacing: Options.margin.inner

        Repeater {
            model: NotificationService.newestFirst.slice(0, 3)

            delegate: Rectangle {
                required property var modelData

                width: 320
                implicitHeight: notifRow.implicitHeight + 20
                color: Colors.base
                radius: Options.radius
                border.width: Options.borderWidth
                border.color: modelData.urgency === NotificationUrgency.Critical
                    ? Colors.red : Colors.peach

                Row {
                    id: notifRow
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 10

                    Rectangle {
                        width: 36
                        height: 36
                        radius: Options.buttonRadius
                        color: Colors.surface0
                        Accessible.ignored: true

                        Icon {
                            anchors.centerIn: parent
                            text: "notifications"
                            font.pixelSize: 18
                            color: Colors.mauve
                        }
                    }

                    Column {
                        width: notifRow.width - 46
                        spacing: 2

                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: modelData.summary
                            font.family: Options.font.family
                            font.pixelSize: 14
                            font.bold: true
                            color: Colors.text
                        }

                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            maximumLineCount: 2
                            text: NotificationService.stripMarkup(modelData.body)
                            font.family: Options.font.family
                            font.pixelSize: 12
                            color: Colors.subtext0
                        }
                    }
                }
            }
        }
    }

    // ── motion: entrance is Hyprland's popin 87%, wrong password shakes ──
    ParallelAnimation {
        id: enterAnim
        ScaleAnimator {
            target: card
            from: Motion.popinFrom
            to: 1
            duration: Motion.popIn
            easing.type: Motion.arrive
        }
        OpacityAnimator {
            target: card
            from: 0
            to: 1
            duration: Motion.popIn
            easing.type: Motion.arrive
        }
    }

    SequentialAnimation {
        id: shakeAnim
        // Animates shakeX, not x: x is a derived binding, and animating a
        // bound property would tear it down. XAnimator can't target a custom
        // property, hence NumberAnimation here.
        NumberAnimation { target: card; property: "shakeX"; to: -8; duration: 50; easing.type: Motion.linear }
        NumberAnimation { target: card; property: "shakeX"; to: 8; duration: 100; easing.type: Motion.inOut }
        NumberAnimation { target: card; property: "shakeX"; to: 0; duration: 50; easing.type: Motion.arrive }
    }

    Connections {
        target: root.context

        function onStateChanged() {
            if (root.context.state === "error") {
                shakeAnim.restart();
                passInput.forceActiveFocus();
            }
        }
    }

    Component.onCompleted: {
        card.scale = Motion.popinFrom;
        card.opacity = 0;
        enterAnim.start();
    }
}