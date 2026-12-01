import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import QtQuick

Scope {
    id: root
    property bool open: false

    IpcHandler {
        target: "launcher"
        function toggle(): void {
            root.open = !root.open
        }
    }

    PanelWindow {
        id: win
        property real slideOffset: root.open ? 0 : 410
        Behavior on slideOffset {
            NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
        }

        visible: root.open || slideOffset < 405
        focusable: true
        exclusionMode: ExclusionMode.Ignore

        anchors {
            bottom: true
            left: Theme.launcherPosition === "left"
            right: Theme.launcherPosition === "right"
        }
        margins { bottom: 0; left: 8; right: 8 }
        implicitWidth: 420
        implicitHeight: 408
        color: "transparent"

        onVisibleChanged: {
            if (visible) {
                searchInput.text = ""
                searchInput.forceActiveFocus()
            }
        }

        readonly property var displayItems: {
            var _pins = Theme.pinnedIds
            var q = searchInput.text.trim().toLowerCase()
            var all = DesktopEntries.applications.values.slice()
            all.sort((a, b) => a.name.localeCompare(b.name))

            if (q !== "") {
                return all
                    .filter(app => app.name.toLowerCase().indexOf(q) >= 0)
                    .map(app => ({ isHeader: false, app: app, pinned: Theme.isPinned(app.id) }))
            }

            var pinned = []
            var unpinned = []
            for (var i = 0; i < all.length; i++) {
                if (Theme.isPinned(all[i].id)) {
                    pinned.push({ isHeader: false, app: all[i], pinned: true })
                } else {
                    unpinned.push({ isHeader: false, app: all[i], pinned: false })
                }
            }

            var items = []
            if (pinned.length > 0) {
                items.push({ isHeader: true, title: "PINNED" })
                items = items.concat(pinned)
                items.push({ isHeader: true, title: "ALL APPS" })
            }
            return items.concat(unpinned)
        }

        Rectangle {
            anchors.fill: parent
            anchors.bottomMargin: 16
            radius: Theme.panelRadius
            color: Theme.panelBg
            border.width: Theme.borderWidth
            border.color: Theme.border

            opacity: root.open ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 180 } }
            transform: Translate { y: win.slideOffset }

            Column {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 10

                // Search bar at the top
                Rectangle {
                    width: parent.width
                    height: 40
                    radius: Theme.isM3 ? height / 2 : 12
                    color: Theme.isM3 ? Theme.surfaceHigh : Theme.surface
                    border.width: Theme.isM3 ? (searchInput.activeFocus ? 2 : 0) : 1
                    border.color: searchInput.activeFocus ? Theme.primary : Theme.border

                    TextInput {
                        id: searchInput
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 14
                        verticalAlignment: TextInput.AlignVCenter
                        color: Theme.text
                        font.family: Theme.uiFont
                        font.pixelSize: 15
                        clip: true

                        Keys.onEscapePressed: root.open = false
                        Keys.onReturnPressed: {
                            for (var i = 0; i < win.displayItems.length; i++) {
                                if (!win.displayItems[i].isHeader) {
                                    win.displayItems[i].app.execute()
                                    root.open = false
                                    break
                                }
                            }
                        }

                        Text {
                            anchors.fill: parent
                            verticalAlignment: TextInput.AlignVCenter
                            text: "Search apps..."
                            color: Theme.textMuted
                            font: searchInput.font
                            visible: searchInput.text === ""
                        }
                    }
                }

                // App list with Pinned section at the top
                ListView {
                    width: parent.width
                    height: parent.height - 50
                    clip: true
                    spacing: 4
                    model: win.displayItems

                    delegate: Item {
                        required property var modelData
                        width: ListView.view.width
                        height: modelData.isHeader ? 24 : 38

                        // Section header
                        Text {
                            visible: modelData.isHeader
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 10
                            text: modelData.title || ""
                            color: modelData.title === "PINNED" ? Theme.primary : Theme.textMuted
                            font.family: Theme.uiFont
                            font.pixelSize: 11
                            font.bold: true
                        }

                        // App row
                        Rectangle {
                            visible: !modelData.isHeader
                            anchors.fill: parent
                            radius: Theme.isM3 ? height / 2 : 10
                            color: itemMouse.containsMouse || pinMouse.containsMouse ? Theme.secondaryContainer : "transparent"

                            MouseArea {
                                id: itemMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                onClicked: (mouse) => {
                                    if (mouse.button === Qt.RightButton) {
                                        Theme.togglePin(modelData.app.id)
                                    } else {
                                        modelData.app.execute()
                                        root.open = false
                                    }
                                }
                            }

                            Row {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 8
                                spacing: 10

                                IconImage {
                                    implicitSize: 22
                                    source: modelData.app ? Quickshell.iconPath(modelData.app.icon, true) : ""
                                    visible: source !== ""
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Text {
                                    width: parent.width - 66
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.app ? modelData.app.name : ""
                                    color: (itemMouse.containsMouse || pinMouse.containsMouse) && Theme.isM3 ? Theme.onSecondaryContainer : Theme.text
                                    font.family: Theme.uiFont
                                    font.pixelSize: 14
                                    elide: Text.ElideRight
                                }

                                Rectangle {
                                    width: 28
                                    height: 28
                                    radius: Theme.isM3 ? 14 : 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: pinMouse.containsMouse ? Theme.surfaceHigh : "transparent"

                                    Text {
                                        anchors.centerIn: parent
                                        text: "\uf08d"
                                        font.family: Theme.monoFont
                                        font.pixelSize: 13
                                        color: modelData.pinned ? Theme.primary : Theme.textMuted
                                    }

                                    MouseArea {
                                        id: pinMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        onClicked: Theme.togglePin(modelData.app.id)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
