import Quickshell
import QtQuick
import Quickshell.Wayland
import "root:/config/"
import "root:/services/"
import "root:/components/"
import "root:/widgets/"

Scope {
    Component.onCompleted: Wallpaper.random()
    WallpaperPicker {}

    Variants {
        model: Quickshell.screens


        PanelWindow {
            id: panelWindow

            Component.onCompleted: Idle.setWindow(panelWindow)


            property var modelData
            screen: modelData
            implicitHeight: 50
            color: "transparent"

            margins {
                top: 0
                left: 0
                right: 0
            }

            anchors {
                top: true
                left: true
                right: true
            }

            Rectangle {
                implicitHeight: parent.height
                implicitWidth: parent.width
                color: Colors.base
                radius: 0
                anchors {
                    top: parent.top
                    left: parent.left
                    right: parent.right
                }

                // Bottom accent line only (the old inner Rectangle covered
                // the outer border on three sides, leaving this one).
                Rectangle {
                    height: Options.borderWidth
                    width: parent.width
                    color: Colors.peach
                    anchors {
                        bottom: parent.bottom
                        left: parent.left
                        right: parent.right
                    }
                }


                Tray {
                    id: tray

                    anchors.verticalCenter: parent.verticalCenter
                    anchors.right: battery.left
                    anchors.rightMargin: Options.margin.inner
                    bar: panelWindow
                }

                PlayerComp {
                    id: player
                    bar: panelWindow
                    anchors.centerIn: parent
                    anchors.verticalCenter: parent.verticalCenter

                }

                Battery {
                    id: battery
                    bar: panelWindow
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.right: audio.left
                    anchors.rightMargin: Options.margin.inner
                }

                AudioComp {
                    id: audio
                    bar: panelWindow
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.right: network.left
                    anchors.rightMargin: Options.margin.inner
                }

                NetworkComp {
                    id: network
                    bar: panelWindow
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.right: dash.left
                    anchors.rightMargin: Options.margin.inner
                }

                DashComp {
                    id: dash
                    bar: panelWindow
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.right: parent.right
                    anchors.rightMargin: Options.margin.outer
                }

                NotificationBadge {
                    id: notifBadge
                    anchors {
                        top: dash.top
                        right: dash.right
                        rightMargin: -4
                        topMargin: -4
                    }
                }

                Workspaces {
                    id: workspaces
                    screen: panelWindow.screen
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    anchors.leftMargin: Options.margin.outer
                }

                ActiveWindow {
                    id: activeWindow
                    screen: panelWindow.screen
                    bar: panelWindow
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: workspaces.right
                    anchors.leftMargin: Options.margin.outer
                    
                }
            }
        }
    }
}
