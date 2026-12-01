import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import QtQuick

Scope {
    id: root
    property int refreshTick: 0

    IpcHandler {
        target: "dock"
        function refresh(): void {
            Theme.reloadPinned()
            root.refreshTick++
        }
    }

    Connections {
        target: Theme
        function onPinnedIdsChanged() { root.refreshTick++ }
    }

    readonly property var dockApps: {
        var _t = root.refreshTick
        var all = DesktopEntries.applications.values
        var result = []
        for (var i = 0; i < Theme.pinnedIds.length; i++) {
            var id = Theme.pinnedIds[i]
            var idLow = (id || "").toLowerCase()
            for (var j = 0; j < all.length; j++) {
                var aid = all[j].id || ""
                if (aid === id || aid.toLowerCase() === idLow) {
                    result.push(all[j])
                    break
                }
            }
        }
        return result
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: dockWin
            required property var modelData
            screen: modelData
            visible: Theme.dockEnabled
            exclusionMode: ExclusionMode.Ignore

            anchors {
                bottom: true
                left: Theme.dockPosition === "left"
                right: Theme.dockPosition === "right"
            }
            margins {
                bottom: 0
                left: 8
                right: 8
            }

            implicitWidth: Math.max(160, dockRow.implicitWidth + 24)
            implicitHeight: 62
            color: "transparent"

            property bool dockRevealed: false

            Timer {
                id: showTimer
                interval: 250
                repeat: false
                onTriggered: dockWin.dockRevealed = true
            }

            Timer {
                id: hideTimer
                interval: 450
                repeat: false
                onTriggered: dockWin.dockRevealed = false
            }

            Item {
                anchors.fill: parent
                HoverHandler {
                    id: dockHover
                    onHoveredChanged: {
                        if (!Theme.dockAutoHide) return
                        if (hovered || edgeHover.hovered) {
                            hideTimer.stop()
                        } else if (dockWin.dockRevealed) {
                            hideTimer.restart()
                        }
                    }
                }

                Item {
                    id: edgeTrigger
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: 6
                    z: 2

                    HoverHandler {
                        id: edgeHover
                        onHoveredChanged: {
                            if (!Theme.dockAutoHide) return
                            if (hovered) {
                                hideTimer.stop()
                                if (!dockWin.dockRevealed) showTimer.restart()
                            } else {
                                showTimer.stop()
                                if (dockWin.dockRevealed && !dockHover.hovered) hideTimer.restart()
                            }
                        }
                    }
                }

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 8
                    height: 54
                    radius: Theme.isM3 ? height / 2 : Math.min(height / 2, Theme.shapeRadius)
                    color: Theme.isM3 && !Theme.liquidGlass ? Theme.surfaceHigh : Theme.panelBg
                    border.width: Theme.borderWidth
                    border.color: Theme.border

                    transform: Translate {
                        y: (Theme.dockAutoHide && !dockWin.dockRevealed) ? 68 : 0
                        Behavior on y { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                    }
                    opacity: (Theme.dockAutoHide && !dockWin.dockRevealed) ? 0.12 : 1.0
                    Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                    Text {
                        anchors.centerIn: parent
                        visible: root.dockApps.length === 0
                        text: "Pin apps in Launcher"
                        color: Theme.textMuted
                        font.family: Theme.uiFont
                        font.pixelSize: 11
                    }

                    Row {
                        id: dockRow
                        anchors.centerIn: parent
                        spacing: 8
                        visible: root.dockApps.length > 0

                        Repeater {
                            model: root.dockApps

                            Rectangle {
                                required property var modelData
                                width: 40
                                height: 40
                                radius: Theme.isM3 ? 14 : Math.min(12, Theme.shapeRadius)
                                color: dMouse.containsMouse ? Theme.secondaryContainer : "transparent"
                                border.width: Theme.isM3 ? 0 : (dMouse.containsMouse ? 1 : 0)
                                border.color: Theme.primary
                                scale: dMouse.containsMouse ? 1.12 : 1.0

                                Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

                                IconImage {
                                    anchors.centerIn: parent
                                    implicitSize: 28
                                    source: Quickshell.iconPath(modelData.icon, true)
                                }

                                MouseArea {
                                    id: dMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: modelData.execute()
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
