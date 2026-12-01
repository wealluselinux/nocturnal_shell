import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

Scope {
    id: root
    property bool open: false
    property bool showKeyBar: false
    property bool loading: false
    property string provider: "antigravity"
    property var messages: []
    property string helperPath: Quickshell.env("HOME") + "/nocturnal/bin/ai-ask"

    IpcHandler {
        target: "ai"
        function toggle(): void {
            root.open = !root.open
        }
    }

    Process {
        id: provProc
        command: [root.helperPath, "--get-provider"]
        stdout: StdioCollector {
            id: pCol
            onStreamFinished: {
                var p = pCol.text.trim()
                if (p) root.provider = p
            }
        }
    }

    Process {
        id: askProc
        stdout: StdioCollector {
            id: aCol
            onStreamFinished: {
                root.loading = false
                var reply = aCol.text.trim()
                if (!reply) reply = "(No response)"
                var next = root.messages.slice()
                next.push({ role: "assistant", text: reply })
                root.messages = next
                chatList.positionViewAtEnd()
            }
        }
    }

    function cycleProvider() {
        var order = ["antigravity", "groq", "gemini", "openai", "ollama"]
        var idx = (order.indexOf(root.provider) + 1) % order.length
        root.provider = order[idx]
        Quickshell.execDetached([root.helperPath, "--set-provider", root.provider])
    }

    function sendMessage(text) {
        var clean = text.trim()
        if (!clean || root.loading) return
        var next = root.messages.slice()
        next.push({ role: "user", text: clean })
        root.messages = next
        root.loading = true
        chatList.positionViewAtEnd()

        var payload = JSON.stringify({ messages: next.slice(-12) })
        askProc.command = ["sh", "-c", "printf '%s' " + JSON.stringify(payload) + " | \"" + root.helperPath + "\""]
        askProc.running = true
    }

    PanelWindow {
        id: win
        visible: root.open || card.opacity > 0.01
        focusable: true
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay

        anchors { top: true; left: true }
        margins { top: 52; left: 8 }
        implicitWidth: 390
        implicitHeight: 560
        color: "transparent"

        onVisibleChanged: {
            if (visible) {
                provProc.running = true
                promptInput.forceActiveFocus()
            }
        }

        Rectangle {
            id: card
            anchors.fill: parent
            radius: Theme.panelRadius
            color: Theme.panelBg
            border.width: Theme.borderWidth
            border.color: Theme.border

            opacity: root.open ? 1 : 0
            transform: Translate { x: root.open ? 0 : -24 }
            Behavior on opacity { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }

            Column {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 10

                // Header
                Row {
                    width: parent.width
                    spacing: 8

                    Text {
                        text: "Nocturnal AI"
                        color: Theme.text
                        font.family: Theme.uiFont
                        font.pixelSize: 15
                        font.bold: true
                        width: parent.width - 194
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Rectangle {
                        width: 96
                        height: 28
                        radius: Theme.isM3 ? height / 2 : 8
                        color: Theme.primaryContainer
                        border.width: Theme.borderWidth
                        border.color: Theme.primary
                        Text {
                            anchors.centerIn: parent
                            text: root.provider
                            color: Theme.isM3 ? Theme.onPrimaryContainer : Theme.primary
                            font.family: Theme.uiFont
                            font.pixelSize: 11
                            font.bold: true
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: root.cycleProvider()
                        }
                    }

                    Rectangle {
                        width: 30
                        height: 28
                        radius: Theme.isM3 ? 14 : 8
                        color: root.showKeyBar ? Theme.secondaryContainer : (Theme.isM3 ? Theme.surfaceHigh : Theme.surface)
                        Text {
                            anchors.centerIn: parent
                            text: "\uf084"
                            color: root.showKeyBar && Theme.isM3 ? Theme.onSecondaryContainer : Theme.text
                            font.family: Theme.monoFont
                            font.pixelSize: 12
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                root.showKeyBar = !root.showKeyBar
                                if (root.showKeyBar) keyInput.forceActiveFocus()
                            }
                        }
                    }

                    Rectangle {
                        width: 44
                        height: 28
                        radius: Theme.isM3 ? 14 : 8
                        color: Theme.isM3 ? Theme.surfaceHigh : Theme.surface
                        Text {
                            anchors.centerIn: parent
                            text: "Clear"
                            color: Theme.textMuted
                            font.family: Theme.uiFont
                            font.pixelSize: 10
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                root.messages = []
                                Quickshell.execDetached([root.helperPath, "--new-chat"])
                            }
                        }
                    }
                }

                // API Key / Model Bar
                Row {
                    visible: root.showKeyBar
                    width: parent.width
                    spacing: 6

                    Rectangle {
                        width: parent.width - 62
                        height: 34
                        radius: Theme.isM3 ? height / 2 : 8
                        color: Theme.isM3 ? Theme.surfaceHigh : Theme.surface
                        border.width: Theme.isM3 ? (keyInput.activeFocus ? 2 : 0) : 1
                        border.color: Theme.primary

                        TextInput {
                            id: keyInput
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            verticalAlignment: TextInput.AlignVCenter
                            color: Theme.text
                            font.family: Theme.uiFont
                            font.pixelSize: 12
                            echoMode: (root.provider === "ollama" || root.provider === "antigravity") ? TextInput.Normal : TextInput.Password

                            Text {
                                anchors.fill: parent
                                verticalAlignment: TextInput.AlignVCenter
                                text: root.provider === "antigravity"
                                    ? "Model or effort (low/medium/high)..."
                                    : (root.provider === "ollama" ? "Ollama model (e.g. llama3.2)" : "Paste " + root.provider + " API key...")
                                color: Theme.textMuted
                                font: keyInput.font
                                visible: keyInput.text === ""
                            }
                        }
                    }

                    Rectangle {
                        width: 56
                        height: 34
                        radius: Theme.isM3 ? height / 2 : 8
                        color: Theme.primary
                        Text {
                            anchors.centerIn: parent
                            text: "Save"
                            color: Theme.onPrimary
                            font.family: Theme.uiFont
                            font.pixelSize: 12
                            font.bold: true
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                Quickshell.execDetached([root.helperPath, "--set-key", root.provider, keyInput.text.trim()])
                                keyInput.text = ""
                                root.showKeyBar = false
                                promptInput.forceActiveFocus()
                            }
                        }
                    }
                }

                // Chat Messages
                Item {
                    width: parent.width
                    height: parent.height - (root.showKeyBar ? 132 : 88)

                    Text {
                        anchors.centerIn: parent
                        visible: root.messages.length === 0
                        text: root.provider === "antigravity"
                            ? "Antigravity Agent ready.\nAsk me to run commands, edit files,\nor control your desktop.\nClick 'antigravity' to switch."
                            : "Ask anything...\nClick 🔑 to set your API key\nor click '" + root.provider + "' to switch."
                        horizontalAlignment: Text.AlignHCenter
                        color: Theme.textMuted
                        font.family: Theme.uiFont
                        font.pixelSize: 12
                        lineHeight: 1.4
                    }

                    ListView {
                        id: chatList
                        anchors.fill: parent
                        clip: true
                        spacing: 8
                        model: root.messages

                        delegate: Rectangle {
                            required property var modelData
                            width: ListView.view.width
                            height: msgText.implicitHeight + 18
                            radius: Theme.itemRadius
                            color: modelData.role === "user"
                                ? Theme.primaryContainer
                                : (Theme.isM3 ? Theme.surfaceHigh : Theme.surface)
                            border.width: Theme.isM3 ? 0 : (modelData.role === "user" ? 1 : 0)
                            border.color: Theme.primary

                            Text {
                                id: msgText
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: 9
                                text: modelData.text
                                color: modelData.role === "user" && Theme.isM3 ? Theme.onPrimaryContainer : Theme.text
                                font.family: Theme.uiFont
                                font.pixelSize: 12
                                wrapMode: Text.WordWrap
                                lineHeight: 1.35
                            }
                        }
                    }
                }

                // Input Bar
                Row {
                    width: parent.width
                    spacing: 8

                    Rectangle {
                        width: parent.width - 58
                        height: 38
                        radius: Theme.isM3 ? height / 2 : 10
                        color: Theme.isM3 ? Theme.surfaceHigh : Theme.surface
                        border.width: Theme.isM3 ? (promptInput.activeFocus ? 2 : 0) : 1
                        border.color: promptInput.activeFocus ? Theme.primary : Theme.border

                        TextInput {
                            id: promptInput
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            verticalAlignment: TextInput.AlignVCenter
                            color: Theme.text
                            font.family: Theme.uiFont
                            font.pixelSize: 13
                            clip: true

                            Keys.onEscapePressed: root.open = false
                            Keys.onReturnPressed: {
                                root.sendMessage(promptInput.text)
                                promptInput.text = ""
                            }

                            Text {
                                anchors.fill: parent
                                verticalAlignment: TextInput.AlignVCenter
                                text: root.loading ? "Thinking..." : "Ask Nocturnal AI..."
                                color: Theme.textMuted
                                font: promptInput.font
                                visible: promptInput.text === ""
                            }
                        }
                    }

                    Rectangle {
                        width: 50
                        height: 38
                        radius: Theme.fabRadius
                        color: Theme.primary
                        Text {
                            anchors.centerIn: parent
                            text: root.loading ? "..." : "\uf1d8"
                            color: Theme.onPrimary
                            font.family: Theme.monoFont
                            font.pixelSize: 14
                            font.bold: true
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                root.sendMessage(promptInput.text)
                                promptInput.text = ""
                            }
                        }
                    }
                }
            }
        }
    }
}
