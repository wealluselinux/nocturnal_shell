import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import QtQuick

Scope {
    id: root
    property bool open: false
    property string activeTab: "home"
    property bool showModGuide: false
    property var installedMods: []
    property var wallpapers: []
    property string homeDir: Quickshell.env("HOME") || ""
    property string osPretty: "Linux"
    property string userHost: Quickshell.env("USER") || "rig"
    property string uptimeStr: "up 0m"
    property string localVer: "1.2.10"
    property string codename: "Nebula"
    property string remoteVer: ""
    property string updateMsg: ""

    readonly property var themePresets: [
        { name: "Nocturnal", bg: "#12131a", accent: "#c9b8ff" },
        { name: "Midnight",  bg: "#0e1420", accent: "#89dceb" },
        { name: "Forest",    bg: "#101714", accent: "#a6e3a1" },
        { name: "Ember",     bg: "#1a1214", accent: "#fab387" },
        { name: "Crimson",   bg: "#191116", accent: "#f38ba8" }
    ]

    readonly property var player: {
        var list = Mpris.players.values
        for (var i = 0; i < list.length; i++) if (list[i].isPlaying) return list[i]
        return list.length > 0 ? list[0] : null
    }

    SystemClock { id: clock; precision: SystemClock.Minutes }

    IpcHandler {
        target: "settings"
        function toggle(): void { root.open = !root.open }
    }

    ColorQuantizer {
        id: quantizer
        depth: ColorQuantizer.Medium
        rescaleSize: 64
        onColorsChanged: {
            if (!colors || colors.length === 0) return
            var best = colors[0], bestScore = -1
            for (var i = 0; i < colors.length; i++) {
                var c = colors[i]
                var score = c.hslSaturation * (1 - Math.abs(c.hslLightness - 0.55))
                if (score > bestScore) { bestScore = score; best = c }
            }
            var tuned = Qt.hsla(best.hslHue, Math.max(0.55, best.hslSaturation), Theme.lightMode ? Math.min(0.45, Math.max(0.32, best.hslLightness)) : Math.max(0.72, best.hslLightness), 1.0)
            Theme.accent = tuned
            Theme.themePreset = "Wallpaper"
            Theme.save()
        }
    }

    function applyWallpaper(pathOrName) {
        if (!pathOrName) return
        Theme.wallpaper = pathOrName
        Theme.save()
        var fullPath = pathOrName.indexOf("/") === 0 ? pathOrName : root.homeDir + "/nocturnal/wallpapers/" + pathOrName
        quantizer.source = "file://" + fullPath
        Quickshell.execDetached([root.homeDir + "/nocturnal/bin/set-wallpaper", fullPath])
    }

    Process {
        id: modsListProc
        command: ["python3", "-c",
            "import json,os,glob\n" +
            "d=os.path.expanduser('~/.config/nocturnal/mods')\n" +
            "os.makedirs(d, exist_ok=True)\n" +
            "out=[]\n" +
            "for p in sorted(glob.glob(d+'/*/mod.json')):\n" +
            "  try:\n" +
            "    m=json.load(open(p)); mid=os.path.basename(os.path.dirname(p))\n" +
            "    out.append({'id':mid,'name':m.get('name',mid),'author':m.get('author','unknown'),'version':m.get('version','1.0'),'description':m.get('description','')})\n" +
            "  except Exception: pass\n" +
            "print(json.dumps(out))"
        ]
        stdout: StdioCollector {
            id: modsCol
            onStreamFinished: {
                try { root.installedMods = JSON.parse(modsCol.text.trim()) || [] }
                catch (e) { root.installedMods = [] }
            }
        }
    }

    Process {
        id: sampleModProc
        command: ["python3", "-c",
            "import json,os\n" +
            "d=os.path.expanduser('~/.config/nocturnal/mods/hello-badge')\n" +
            "os.makedirs(d, exist_ok=True)\n" +
            "json.dump({'name':'Hello Badge','author':'rig','version':'1.0.0','description':'Sample floating badge mod'}, open(d+'/mod.json','w'), indent=2)\n" +
            "qml='''import Quickshell\\nimport Quickshell.Wayland\\nimport QtQuick\\n\\nPanelWindow {\\n    exclusionMode: ExclusionMode.Ignore\\n    WlrLayershell.layer: WlrLayer.Bottom\\n    anchors { bottom: true; right: true }\\n    margins { bottom: 16; right: 16 }\\n    implicitWidth: 160; implicitHeight: 40; color: \"transparent\"\\n    Rectangle {\\n        anchors.fill: parent; radius: Theme.shapeRadius; color: Theme.panelBg; border.width: 1; border.color: Theme.accent\\n        Text { anchors.centerIn: parent; text: \"Nocturnal Mod!\"; color: Theme.text; font.family: \"JetBrainsMono Nerd Font\"; font.pixelSize: 12; font.bold: true }\\n    }\\n}\\n'''\n" +
            "open(d+'/main.qml','w').write(qml)"
        ]
        onExited: modsListProc.running = true
    }

    Process {
        id: verProc
        command: ["sh", "-c", "v=$(cat \"$HOME/nocturnal/VERSION\" 2>/dev/null || echo 1.2.10); c=$(cat \"$HOME/nocturnal/CODENAME\" 2>/dev/null || echo Nebula); echo \"$v|$c\""]
        stdout: StdioCollector {
            id: vCol
            onStreamFinished: {
                var p = vCol.text.trim().split("|")
                if (p[0]) root.localVer = p[0]
                if (p.length > 1 && p[1]) root.codename = p[1]
            }
        }
    }

    Process {
        id: checkUpdProc
        command: ["curl", "-fsSL", "-m", "8", "https://raw.githubusercontent.com/wealluselinux/nocturnal_shell/main/VERSION"]
        stdout: StdioCollector {
            id: uCol
            onStreamFinished: {
                var r = uCol.text.trim()
                if (!r) { root.updateMsg = "Could not reach GitHub"; return }
                root.remoteVer = r
                root.updateMsg = (r !== root.localVer) ? ("Update available: v" + r) : ("Up to date (v" + root.localVer + ")")
            }
        }
    }

    Process {
        id: osProc
        command: ["sh", "-c", "os=$(. /etc/os-release 2>/dev/null && echo \"${PRETTY_NAME:-Linux}\"); uh=$(whoami)@$(hostname); up=$(uptime -p 2>/dev/null | sed -E 's/up //; s/ minutes?/m/; s/ hours?/h/'); echo \"$os|$uh|$up\""]
        stdout: StdioCollector {
            id: osCol
            onStreamFinished: {
                var p = osCol.text.trim().split("|")
                if (p.length >= 3) {
                    if (p[0]) root.osPretty = p[0]
                    if (p[1]) root.userHost = p[1]
                    if (p[2]) root.uptimeStr = p[2]
                }
            }
        }
    }

    Process {
        id: wallListProc
        command: ["sh", "-c", "find \"$HOME/nocturnal/wallpapers\" \"$HOME/Pictures/Wallpapers\" -maxdepth 1 -type f \\( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' \\) 2>/dev/null | sort"]
        stdout: StdioCollector {
            id: wallCollector
            onStreamFinished: root.wallpapers = wallCollector.text.trim().split("\n").filter(l => l.length > 0)
        }
    }

    Process {
        id: browseWallProc
        command: ["sh", "-c", "if command -v kdialog >/dev/null 2>&1; then QT_QPA_PLATFORMTHEME=kde kdialog --getopenfilename \"$HOME/Pictures\" \"Images (*.png *.jpg *.jpeg *.webp)\"; elif command -v zenity >/dev/null 2>&1; then zenity --file-selection --file-filter=\"Images | *.png *.jpg *.jpeg *.webp\"; fi"]
        stdout: StdioCollector {
            id: browseCollector
            onStreamFinished: { var chosen = browseCollector.text.trim(); if (chosen.length > 0) root.applyWallpaper(chosen) }
        }
    }

    PanelWindow {
        id: win
        visible: root.open
        focusable: true
        exclusionMode: ExclusionMode.Ignore

        implicitWidth: 740
        implicitHeight: 560
        color: "transparent"

        onVisibleChanged: { if (visible) { wallListProc.running = true; osProc.running = true; verProc.running = true; modsListProc.running = true } }

        Rectangle {
            id: card
            anchors.fill: parent
            radius: Theme.shapeRadius
            color: Theme.panelBg
            border.width: 1
            border.color: Theme.border

            opacity: root.open ? 1 : 0
            scale: root.open ? 1.0 : 0.94
            Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }

            Row {
                anchors.fill: parent

                // LEFT ICON RAIL
                Rectangle {
                    width: 56
                    height: parent.height
                    color: Theme.surface
                    radius: Theme.shapeRadius

                    Column {
                        anchors.top: parent.top
                        anchors.topMargin: 16
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 10

                        Repeater {
                            model: [
                                { id: "home",      icon: "\uf015" },
                                { id: "themes",    icon: "\uf1fc" },
                                { id: "wallpaper", icon: "\uf03e" },
                                { id: "position",  icon: "\uf009" },
                                { id: "mods",      icon: "\uf12e" },
                                { id: "about",     icon: "\uf05a" }
                            ]

                            Rectangle {
                                required property var modelData
                                width: 38; height: 38; radius: 10
                                color: root.activeTab === modelData.id ? Theme.accent : (railMouse.containsMouse ? Theme.surface : "transparent")
                                Behavior on color { ColorAnimation { duration: 140 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.icon
                                    color: root.activeTab === modelData.id ? (Theme.lightMode ? "#ffffff" : "#12131a") : Theme.textMuted
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 16
                                }

                                MouseArea {
                                    id: railMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: root.activeTab = modelData.id
                                }
                            }
                        }
                    }
                }

                Rectangle { width: 1; height: parent.height; color: Theme.border }

                // MAIN CONTENT AREA
                Column {
                    width: parent.width - 57
                    height: parent.height
                    padding: 18
                    spacing: 12

                    // Top title + close
                    Row {
                        width: parent.width - 36
                        Text {
                            text: root.activeTab.charAt(0).toUpperCase() + root.activeTab.slice(1)
                            color: Theme.text
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 16
                            font.bold: true
                            width: parent.width - 24
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Text {
                            text: "✕"
                            color: Theme.textMuted
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 16
                            MouseArea { anchors.fill: parent; onClicked: root.open = false }
                        }
                    }

                    Item {
                        width: parent.width - 36
                        height: parent.height - 68

                        // TAB 0: HOME
                        Column {
                            visible: root.activeTab === "home"
                            anchors.fill: parent
                            spacing: 12

                            Rectangle {
                                width: parent.width
                                height: 150
                                radius: 14
                                color: Theme.surface
                                border.width: 1; border.color: Theme.border
                                clip: true

                                Image {
                                    anchors.fill: parent
                                    source: Theme.wallpaper ? ("file://" + (Theme.wallpaper.indexOf("/") === 0 ? Theme.wallpaper : root.homeDir + "/nocturnal/wallpapers/" + Theme.wallpaper)) : ""
                                    fillMode: Image.PreserveAspectCrop
                                    opacity: 0.28
                                    visible: source !== ""
                                }

                                Row {
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.left: parent.left
                                    anchors.leftMargin: 22
                                    spacing: 18

                                    Rectangle {
                                        width: 82; height: 82; radius: 41
                                        color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.2)
                                        border.width: 2; border.color: Theme.accent
                                        MoonLogo { anchors.centerIn: parent; width: 54; height: 54 }
                                    }

                                    Column {
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 4
                                        Text { text: root.userHost.toUpperCase(); color: Theme.text; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 18; font.bold: true }
                                        Text { text: (Theme.lightMode ? "Daylight Shell" : "Nocturnal Shell") + " v" + root.localVer + " (" + root.codename + ")"; color: Theme.accent; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12; font.bold: true }
                                        Text { text: "Uptime - " + root.uptimeStr; color: Theme.textMuted; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11 }
                                    }
                                }
                            }

                            Row {
                                width: parent.width
                                height: parent.height - 162
                                spacing: 12

                                Column {
                                    width: parent.width * 0.48
                                    height: parent.height
                                    spacing: 10

                                    Rectangle {
                                        width: parent.width; height: 130; radius: 14; color: Theme.surface; border.width: 1; border.color: Theme.border
                                        Row {
                                            anchors.fill: parent; anchors.margins: 12; spacing: 12
                                            Rectangle {
                                                width: 84; height: 84; radius: 10; color: Theme.surface; clip: true; anchors.verticalCenter: parent.verticalCenter
                                                Image { anchors.fill: parent; source: root.player && root.player.trackArtUrl ? root.player.trackArtUrl : ""; fillMode: Image.PreserveAspectCrop; visible: source !== "" }
                                                Text { anchors.centerIn: parent; text: "\uf001"; color: Theme.textMuted; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 22; visible: !root.player || !root.player.trackArtUrl }
                                            }
                                            Column {
                                                width: parent.width - 96; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                                                Text { width: parent.width; text: root.player && root.player.trackTitle ? root.player.trackTitle : "Nothing playing"; color: Theme.text; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 13; font.bold: true; elide: Text.ElideRight }
                                                Text { width: parent.width; text: root.player && root.player.trackArtist ? root.player.trackArtist : "No artist"; color: Theme.textMuted; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11; elide: Text.ElideRight }
                                                Row {
                                                    spacing: 12
                                                    Text { text: "\uf048"; color: Theme.textMuted; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 13; MouseArea { anchors.fill: parent; onClicked: if (root.player && root.player.canGoPrevious) root.player.previous() } }
                                                    Text { text: root.player && root.player.isPlaying ? "\uf04c" : "\uf04b"; color: Theme.accent; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 13; MouseArea { anchors.fill: parent; onClicked: if (root.player && root.player.canTogglePlaying) root.player.togglePlaying() } }
                                                    Text { text: "\uf051"; color: Theme.textMuted; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 13; MouseArea { anchors.fill: parent; onClicked: if (root.player && root.player.canGoNext) root.player.next() } }
                                                }
                                            }
                                        }
                                    }

                                    Rectangle {
                                        width: parent.width; height: parent.height - 140; radius: 14; color: Theme.surface; border.width: 1; border.color: Theme.border
                                        Row {
                                            anchors.centerIn: parent; spacing: 14
                                            Text { text: Qt.formatDateTime(clock.date, Theme.use24h ? "HH:mm" : "h:mm"); color: Theme.text; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 28; font.bold: true }
                                            Column {
                                                anchors.verticalCenter: parent.verticalCenter
                                                Text { text: Qt.formatDateTime(clock.date, "dddd"); color: Theme.accent; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12; font.bold: true }
                                                Text { text: Qt.formatDateTime(clock.date, "MMM d, yyyy"); color: Theme.textMuted; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11 }
                                            }
                                        }
                                    }
                                }

                                Grid {
                                    width: parent.width * 0.52 - 12
                                    height: parent.height
                                    columns: 2
                                    spacing: 8

                                    Rectangle {
                                        width: (parent.width - 8) / 2; height: (parent.height - 24) / 4; radius: 12
                                        color: Theme.lightMode ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.25) : Theme.surface
                                        border.width: 1; border.color: Theme.accent
                                        Column { anchors.centerIn: parent; spacing: 2; Text { anchors.horizontalCenter: parent.horizontalCenter; text: Theme.lightMode ? "\uf185" : "\uf186"; color: Theme.accent; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 16 } Text { anchors.horizontalCenter: parent.horizontalCenter; text: Theme.lightMode ? "Daylight" : "Nocturnal"; color: Theme.text; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11 } }
                                        MouseArea {
                                            anchors.fill: parent
                                            onClicked: {
                                                root.open = false
                                                Theme.lightMode = !Theme.lightMode
                                                if (Theme.lightMode && Theme.accent.toString() === "#c9b8ff") Theme.accent = "#6b4ce6"
                                                else if (!Theme.lightMode && Theme.accent.toString() === "#6b4ce6") Theme.accent = "#c9b8ff"
                                                Theme.save()
                                                root.applyWallpaper(Theme.lightMode ? "wall1.jpg" : "wall0.png")
                                                Quickshell.execDetached(["quickshell", "ipc", "-p", root.homeDir + "/nocturnal/quickshell/shell.qml", "call", "splash", "play"])
                                            }
                                        }
                                    }

                                    Rectangle {
                                        width: (parent.width - 8) / 2; height: (parent.height - 24) / 4; radius: 12
                                        color: Theme.liquidGlass ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.25) : Theme.surface
                                        border.width: Theme.liquidGlass ? 1 : 0; border.color: Theme.accent
                                        Column { anchors.centerIn: parent; spacing: 2; Text { anchors.horizontalCenter: parent.horizontalCenter; text: "\uf043"; color: Theme.liquidGlass ? Theme.accent : Theme.textMuted; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 16 } Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Liquid Glass"; color: Theme.text; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11 } }
                                        MouseArea { anchors.fill: parent; onClicked: { Theme.liquidGlass = !Theme.liquidGlass; Theme.save() } }
                                    }

                                    Rectangle {
                                        width: (parent.width - 8) / 2; height: (parent.height - 24) / 4; radius: 12
                                        color: Theme.weatherEffects ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.25) : Theme.surface
                                        border.width: Theme.weatherEffects ? 1 : 0; border.color: Theme.accent
                                        Column { anchors.centerIn: parent; spacing: 2; Text { anchors.horizontalCenter: parent.horizontalCenter; text: "\uf0c2"; color: Theme.weatherEffects ? Theme.accent : Theme.textMuted; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 16 } Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Weather FX"; color: Theme.text; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11 } }
                                        MouseArea { anchors.fill: parent; onClicked: { Theme.weatherEffects = !Theme.weatherEffects; Theme.save() } }
                                    }

                                    Rectangle {
                                        width: (parent.width - 8) / 2; height: (parent.height - 24) / 4; radius: 12
                                        color: Theme.fastfetchLogo ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.25) : Theme.surface
                                        border.width: Theme.fastfetchLogo ? 1 : 0; border.color: Theme.accent
                                        Column { anchors.centerIn: parent; spacing: 2; Text { anchors.horizontalCenter: parent.horizontalCenter; text: "\uf120"; color: Theme.fastfetchLogo ? Theme.accent : Theme.textMuted; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 16 } Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Fastfetch"; color: Theme.text; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11 } }
                                        MouseArea { anchors.fill: parent; onClicked: { Theme.fastfetchLogo = !Theme.fastfetchLogo; Theme.save() } }
                                    }

                                    Rectangle {
                                        width: (parent.width - 8) / 2; height: (parent.height - 24) / 4; radius: 12
                                        color: Theme.dockEnabled ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.25) : Theme.surface
                                        border.width: Theme.dockEnabled ? 1 : 0; border.color: Theme.accent
                                        Column { anchors.centerIn: parent; spacing: 2; Text { anchors.horizontalCenter: parent.horizontalCenter; text: "\uf0c9"; color: Theme.dockEnabled ? Theme.accent : Theme.textMuted; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 16 } Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Dock"; color: Theme.text; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11 } }
                                        MouseArea { anchors.fill: parent; onClicked: { Theme.dockEnabled = !Theme.dockEnabled; Theme.save() } }
                                    }

                                    Rectangle {
                                        width: (parent.width - 8) / 2; height: (parent.height - 24) / 4; radius: 12
                                        color: Theme.widgetsEnabled ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.25) : Theme.surface
                                        border.width: Theme.widgetsEnabled ? 1 : 0; border.color: Theme.accent
                                        Column { anchors.centerIn: parent; spacing: 2; Text { anchors.horizontalCenter: parent.horizontalCenter; text: "\uf009"; color: Theme.widgetsEnabled ? Theme.accent : Theme.textMuted; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 16 } Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Widgets"; color: Theme.text; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11 } }
                                        MouseArea { anchors.fill: parent; onClicked: { Theme.widgetsEnabled = !Theme.widgetsEnabled; Theme.save() } }
                                    }

                                    Rectangle {
                                        width: (parent.width - 8) / 2; height: (parent.height - 24) / 4; radius: 12
                                        color: Theme.cavaEnabled ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.25) : Theme.surface
                                        border.width: Theme.cavaEnabled ? 1 : 0; border.color: Theme.accent
                                        Column { anchors.centerIn: parent; spacing: 2; Text { anchors.horizontalCenter: parent.horizontalCenter; text: "\uf001"; color: Theme.cavaEnabled ? Theme.accent : Theme.textMuted; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 16 } Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Cava"; color: Theme.text; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11 } }
                                        MouseArea { anchors.fill: parent; onClicked: { Theme.cavaEnabled = !Theme.cavaEnabled; Theme.save() } }
                                    }

                                    Rectangle {
                                        width: (parent.width - 8) / 2; height: (parent.height - 24) / 4; radius: 12
                                        color: Theme.blurEnabled ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.25) : Theme.surface
                                        border.width: Theme.blurEnabled ? 1 : 0; border.color: Theme.accent
                                        Column { anchors.centerIn: parent; spacing: 2; Text { anchors.horizontalCenter: parent.horizontalCenter; text: "\uf0d0"; color: Theme.blurEnabled ? Theme.accent : Theme.textMuted; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 16 } Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Blur"; color: Theme.text; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11 } }
                                        MouseArea { anchors.fill: parent; onClicked: { Theme.blurEnabled = !Theme.blurEnabled; Theme.save() } }
                                    }
                                }
                            }
                        }

                        // TAB 1: THEMES
                        Column {
                            visible: root.activeTab === "themes"
                            anchors.fill: parent; spacing: 10

                            Text { text: "PRESETS"; color: Theme.accent; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11; font.bold: true }
                            Column {
                                width: parent.width; spacing: 6
                                Repeater {
                                    model: root.themePresets
                                    Rectangle {
                                        required property var modelData
                                        width: parent.width; height: 34; radius: 10
                                        color: Theme.themePreset === modelData.name ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.2) : Theme.surface
                                        border.width: Theme.themePreset === modelData.name ? 1 : 0; border.color: Theme.accent
                                        Row { anchors.fill: parent; anchors.leftMargin: 12; spacing: 12; Rectangle { width: 18; height: 18; radius: 9; color: modelData.accent; anchors.verticalCenter: parent.verticalCenter } Text { text: modelData.name; color: Theme.text; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 13; anchors.verticalCenter: parent.verticalCenter } }
                                        MouseArea { anchors.fill: parent; onClicked: { Theme.themePreset = modelData.name; Theme.accent = modelData.accent; Theme.save() } }
                                    }
                                }
                            }

                            Text { text: "TRANSPARENCY, GLASS & WEATHER"; color: Theme.accent; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11; font.bold: true }
                            Row {
                                spacing: 8
                                Repeater {
                                    model: [{ label: "50%", val: 0.50 }, { label: "70%", val: 0.70 }, { label: "85%", val: 0.85 }, { label: "100%", val: 1.00 }]
                                    Rectangle { required property var modelData; width: 68; height: 30; radius: 8; color: Math.abs(Theme.panelOpacity - modelData.val) < 0.05 ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22) : Theme.surface; border.width: Math.abs(Theme.panelOpacity - modelData.val) < 0.05 ? 1 : 0; border.color: Theme.accent; Text { anchors.centerIn: parent; text: modelData.label; color: Theme.text; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11 } MouseArea { anchors.fill: parent; onClicked: { Theme.panelOpacity = modelData.val; Theme.save() } } }
                                }
                                Rectangle {
                                    width: 124; height: 30; radius: 8
                                    color: Theme.liquidGlass ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22) : Theme.surface
                                    border.width: Theme.liquidGlass ? 1 : 0; border.color: Theme.accent
                                    Text { anchors.centerIn: parent; text: Theme.liquidGlass ? "Liquid Glass: ON" : "Liquid Glass"; color: Theme.text; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11 }
                                    MouseArea { anchors.fill: parent; onClicked: { Theme.liquidGlass = !Theme.liquidGlass; Theme.save() } }
                                }
                                Rectangle {
                                    width: 116; height: 30; radius: 8
                                    color: Theme.weatherEffects ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22) : Theme.surface
                                    border.width: Theme.weatherEffects ? 1 : 0; border.color: Theme.accent
                                    Text { anchors.centerIn: parent; text: Theme.weatherEffects ? "Weather FX: ON" : "Weather FX"; color: Theme.text; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11 }
                                    MouseArea { anchors.fill: parent; onClicked: { Theme.weatherEffects = !Theme.weatherEffects; Theme.save() } }
                                }
                            }
                            Row {
                                spacing: 8
                                Repeater {
                                    model: [{ label: "Square", val: 2 }, { label: "Soft", val: 10 }, { label: "Round", val: 18 }, { label: "Pill", val: 24 }]
                                    Rectangle { required property var modelData; width: 78; height: 30; radius: Math.min(15, modelData.val); color: Theme.shapeRadius === modelData.val ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22) : Theme.surface; border.width: Theme.shapeRadius === modelData.val ? 1 : 0; border.color: Theme.accent; Text { anchors.centerIn: parent; text: modelData.label; color: Theme.text; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11 } MouseArea { anchors.fill: parent; onClicked: { Theme.shapeRadius = modelData.val; Theme.rounding = modelData.val; Theme.save(); Quickshell.execDetached(["hyprctl", "keyword", "decoration:rounding", String(modelData.val)]) } } }
                                }
                            }

                            Row {
                                spacing: 8
                                Rectangle { width: 110; height: 30; radius: 8; color: Theme.use24h ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22) : Theme.surface; border.width: Theme.use24h ? 1 : 0; border.color: Theme.accent; Text { anchors.centerIn: parent; text: Theme.use24h ? "Clock: 24h" : "Clock: 12h"; color: Theme.text; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11 } MouseArea { anchors.fill: parent; onClicked: { Theme.use24h = !Theme.use24h; Theme.save() } } }
                                Repeater {
                                    model: [75, 85, 100]
                                    Rectangle { required property int modelData; width: 68; height: 30; radius: 8; color: Theme.volumeLimit === modelData ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22) : Theme.surface; border.width: Theme.volumeLimit === modelData ? 1 : 0; border.color: Theme.accent; Text { anchors.centerIn: parent; text: "Max " + modelData + "%"; color: Theme.text; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11 } MouseArea { anchors.fill: parent; onClicked: { Theme.volumeLimit = modelData; Theme.save() } } }
                                }
                            }
                        }

                        // TAB 2: WALLPAPER
                        Column {
                            visible: root.activeTab === "wallpaper"
                            anchors.fill: parent; spacing: 10
                            Row {
                                width: parent.width
                                Text { text: "Select Wallpaper"; color: Theme.textMuted; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12; width: parent.width - 130; anchors.verticalCenter: parent.verticalCenter }
                                Rectangle { width: 130; height: 32; radius: 8; color: Theme.surface; border.width: 1; border.color: Theme.accent; Text { anchors.centerIn: parent; text: "Browse File..."; color: Theme.text; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12 } MouseArea { anchors.fill: parent; onClicked: browseWallProc.running = true } }
                            }
                            GridView {
                                width: parent.width; height: parent.height - 42; cellWidth: 162; cellHeight: 102; clip: true; model: root.wallpapers
                                delegate: Rectangle {
                                    required property string modelData
                                    width: 154; height: 94; radius: 10; color: Theme.surface; border.width: Theme.wallpaper === modelData ? 2 : 1; border.color: Theme.wallpaper === modelData ? Theme.accent : Theme.border; clip: true
                                    Image { anchors.fill: parent; anchors.margins: 2; source: "file://" + (modelData.indexOf("/") === 0 ? modelData : root.homeDir + "/nocturnal/wallpapers/" + modelData); fillMode: Image.PreserveAspectCrop; asynchronous: true }
                                    MouseArea { anchors.fill: parent; onClicked: root.applyWallpaper(modelData) }
                                }
                            }
                        }

                        // TAB 3: POSITION & WIDGETS
                        Column {
                            visible: root.activeTab === "position"
                            anchors.fill: parent; spacing: 10

                            Text { text: "WIDGETS & DOCK"; color: Theme.accent; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11; font.bold: true }
                            Row {
                                spacing: 6
                                Repeater {
                                    model: [{ label: "Clock", key: "widgetClock" }, { label: "Analog", key: "widgetAnalog" }, { label: "Music", key: "widgetMusic" }, { label: "Sound", key: "widgetSound" }, { label: "Photo", key: "widgetPhoto" }, { label: "Quote", key: "widgetQuote" }]
                                    Rectangle { required property var modelData; width: 68; height: 32; radius: 8; color: Theme[modelData.key] ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22) : Theme.surface; border.width: Theme[modelData.key] ? 1 : 0; border.color: Theme.accent; Text { anchors.centerIn: parent; text: modelData.label; color: Theme.text; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11 } MouseArea { anchors.fill: parent; onClicked: { Theme[modelData.key] = !Theme[modelData.key]; Theme.save() } } }
                                }
                                Rectangle { width: 64; height: 32; radius: 8; color: Theme.surface; Text { anchors.centerIn: parent; text: "Reset"; color: Theme.accent; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11 } MouseArea { anchors.fill: parent; onClicked: Quickshell.execDetached(["quickshell", "ipc", "-p", root.homeDir + "/nocturnal/quickshell/shell.qml", "call", "widgets", "reset"]) } }
                            }
                            Row {
                                spacing: 8
                                Rectangle { width: 106; height: 30; radius: 8; color: Theme.dockEnabled ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22) : Theme.surface; border.width: Theme.dockEnabled ? 1 : 0; border.color: Theme.accent; Text { anchors.centerIn: parent; text: Theme.dockEnabled ? "Dock: ON" : "Dock: OFF"; color: Theme.text; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11 } MouseArea { anchors.fill: parent; onClicked: { Theme.dockEnabled = !Theme.dockEnabled; Theme.save() } } }
                                Rectangle { width: 136; height: 30; radius: 8; color: Theme.dockAutoHide ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22) : Theme.surface; border.width: Theme.dockAutoHide ? 1 : 0; border.color: Theme.accent; Text { anchors.centerIn: parent; text: Theme.dockAutoHide ? "AutoHide: ON" : "AutoHide: OFF"; color: Theme.text; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11 } MouseArea { anchors.fill: parent; onClicked: { Theme.dockAutoHide = !Theme.dockAutoHide; Theme.save() } } }
                                Rectangle { width: 118; height: 30; radius: 8; color: Theme.surface; border.width: 1; border.color: Theme.accent; Text { anchors.centerIn: parent; text: "Refresh Dock"; color: Theme.accent; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11; font.bold: true } MouseArea { anchors.fill: parent; onClicked: Quickshell.execDetached(["quickshell", "ipc", "-p", root.homeDir + "/nocturnal/quickshell/shell.qml", "call", "dock", "refresh"]) } }
                                Rectangle { width: 102; height: 30; radius: 8; color: Theme.cavaEnabled ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22) : Theme.surface; border.width: Theme.cavaEnabled ? 1 : 0; border.color: Theme.accent; Text { anchors.centerIn: parent; text: Theme.cavaEnabled ? "Cava: ON" : "Cava: OFF"; color: Theme.text; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11 } MouseArea { anchors.fill: parent; onClicked: { Theme.cavaEnabled = !Theme.cavaEnabled; Theme.save() } } }
                            }

                            Text { text: "BAR POSITION"; color: Theme.accent; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11; font.bold: true }
                            Row {
                                spacing: 8
                                Repeater { model: ["top", "bottom", "left", "right"]; Rectangle { required property string modelData; width: 88; height: 34; radius: 8; color: Theme.barPosition === modelData ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22) : Theme.surface; border.width: Theme.barPosition === modelData ? 1 : 0; border.color: Theme.accent; Text { anchors.centerIn: parent; text: modelData.charAt(0).toUpperCase() + modelData.slice(1); color: Theme.text; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12 } MouseArea { anchors.fill: parent; onClicked: { Theme.barPosition = modelData; Theme.save() } } } }
                            }

                            Text { text: "DOCK POSITION"; color: Theme.accent; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11; font.bold: true }
                            Row {
                                spacing: 10
                                Repeater { model: ["left", "middle", "right"]; Rectangle { required property string modelData; width: 110; height: 34; radius: 8; color: Theme.dockPosition === modelData ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22) : Theme.surface; border.width: Theme.dockPosition === modelData ? 1 : 0; border.color: Theme.accent; Text { anchors.centerIn: parent; text: modelData.charAt(0).toUpperCase() + modelData.slice(1); color: Theme.text; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12 } MouseArea { anchors.fill: parent; onClicked: { Theme.dockPosition = modelData; Theme.save() } } } }
                            }

                            Text { text: "APP CHOOSER POSITION"; color: Theme.accent; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11; font.bold: true }
                            Row {
                                spacing: 10
                                Repeater { model: ["left", "middle", "right"]; Rectangle { required property string modelData; width: 110; height: 34; radius: 8; color: Theme.launcherPosition === modelData ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22) : Theme.surface; border.width: Theme.launcherPosition === modelData ? 1 : 0; border.color: Theme.accent; Text { anchors.centerIn: parent; text: modelData.charAt(0).toUpperCase() + modelData.slice(1); color: Theme.text; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12 } MouseArea { anchors.fill: parent; onClicked: { Theme.launcherPosition = modelData; Theme.save() } } } }
                            }
                        }

                        // TAB 4: MODS
                        Column {
                            visible: root.activeTab === "mods"
                            anchors.fill: parent
                            spacing: 10

                            Row {
                                width: parent.width
                                spacing: 8
                                Rectangle {
                                    width: 116; height: 30; radius: 8; color: Theme.surface; border.width: 1; border.color: Theme.border
                                    Text { anchors.centerIn: parent; text: "Open Folder"; color: Theme.text; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11 }
                                    MouseArea { anchors.fill: parent; onClicked: Quickshell.execDetached(["sh", "-c", "mkdir -p \"$HOME/.config/nocturnal/mods\" && dolphin \"$HOME/.config/nocturnal/mods\""]) }
                                }
                                Rectangle {
                                    width: 122; height: 30; radius: 8; color: Theme.surface; border.width: 1; border.color: Theme.border
                                    Text { anchors.centerIn: parent; text: "+ Sample Mod"; color: Theme.accent; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11; font.bold: true }
                                    MouseArea { anchors.fill: parent; onClicked: sampleModProc.running = true }
                                }
                                Rectangle {
                                    width: 84; height: 30; radius: 8; color: Theme.surface; border.width: 1; border.color: Theme.border
                                    Text { anchors.centerIn: parent; text: "Refresh"; color: Theme.text; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11 }
                                    MouseArea { anchors.fill: parent; onClicked: modsListProc.running = true }
                                }
                                Rectangle {
                                    width: 146; height: 30; radius: 8
                                    color: root.showModGuide ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.25) : Theme.surface
                                    border.width: 1; border.color: Theme.accent
                                    Text { anchors.centerIn: parent; text: root.showModGuide ? "Back to Mods" : "How to Make"; color: Theme.text; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11; font.bold: true }
                                    MouseArea { anchors.fill: parent; onClicked: root.showModGuide = !root.showModGuide }
                                }
                            }

                            Item {
                                visible: !root.showModGuide
                                width: parent.width
                                height: parent.height - 42

                                Text {
                                    anchors.centerIn: parent
                                    visible: root.installedMods.length === 0
                                    horizontalAlignment: Text.AlignHCenter
                                    text: "No mods installed in ~/.config/nocturnal/mods\nClick '+ Sample Mod' to try one or 'How to Make' to build your own!"
                                    color: Theme.textMuted
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 12
                                    lineHeight: 1.5
                                }

                                ListView {
                                    anchors.fill: parent
                                    clip: true
                                    spacing: 8
                                    model: root.installedMods
                                    delegate: Rectangle {
                                        required property var modelData
                                        readonly property bool enabled: Theme.isModEnabled(modelData.id)
                                        width: ListView.view.width
                                        height: 64
                                        radius: 10
                                        color: Theme.surface
                                        border.width: 1
                                        border.color: enabled ? Theme.accent : Theme.border

                                        Row {
                                            anchors.fill: parent
                                            anchors.margins: 12
                                            spacing: 12

                                            Column {
                                                width: parent.width - 110
                                                anchors.verticalCenter: parent.verticalCenter
                                                spacing: 3
                                                Text { text: modelData.name + "  v" + modelData.version + "  ·  by " + modelData.author; color: Theme.text; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12; font.bold: true; elide: Text.ElideRight; width: parent.width }
                                                Text { text: modelData.description || ("Folder: ~/.config/nocturnal/mods/" + modelData.id); color: Theme.textMuted; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11; elide: Text.ElideRight; width: parent.width }
                                            }

                                            Rectangle {
                                                width: 90; height: 32; radius: 8
                                                anchors.verticalCenter: parent.verticalCenter
                                                color: enabled ? Theme.accent : Theme.panelBg
                                                border.width: 1; border.color: Theme.accent
                                                Text {
                                                    anchors.centerIn: parent
                                                    text: enabled ? "Enabled" : "Enable"
                                                    color: enabled ? (Theme.lightMode ? "#ffffff" : "#12131a") : Theme.text
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: 11
                                                    font.bold: true
                                                }
                                                MouseArea { anchors.fill: parent; onClicked: Theme.toggleMod(modelData.id) }
                                            }
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                visible: root.showModGuide
                                width: parent.width
                                height: parent.height - 42
                                radius: 12
                                color: Theme.surface
                                border.width: 1
                                border.color: Theme.border

                                Flickable {
                                    anchors.fill: parent
                                    anchors.margins: 14
                                    contentHeight: guideText.implicitHeight
                                    clip: true

                                    Text {
                                        id: guideText
                                        width: parent.width
                                        color: Theme.text
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 11
                                        wrapMode: Text.WordWrap
                                        lineHeight: 1.45
                                        text: "HOW TO MAKE A NOCTURNAL MOD\n\n" +
                                              "1. Create a folder in:\n" +
                                              "   ~/.config/nocturnal/mods/my-mod/\n" +
                                              "   (Kept outside ~/nocturnal so updates never erase your mods!)\n\n" +
                                              "2. Add mod.json inside that folder:\n" +
                                              "   {\n" +
                                              "     \"name\": \"My Mod\",\n" +
                                              "     \"author\": \"yourname\",\n" +
                                              "     \"version\": \"1.0.0\",\n" +
                                              "     \"description\": \"What your mod does\"\n" +
                                              "   }\n\n" +
                                              "3. Add main.qml inside that folder:\n" +
                                              "   import Quickshell\n" +
                                              "   import Quickshell.Wayland\n" +
                                              "   import QtQuick\n\n" +
                                              "   PanelWindow {\n" +
                                              "     exclusionMode: ExclusionMode.Ignore\n" +
                                              "     WlrLayershell.layer: WlrLayer.Bottom\n" +
                                              "     anchors { bottom: true; right: true }\n" +
                                              "     implicitWidth: 160; implicitHeight: 40\n" +
                                              "     color: \"transparent\"\n" +
                                              "     Rectangle {\n" +
                                              "       anchors.fill: parent; radius: Theme.shapeRadius\n" +
                                              "       color: Theme.panelBg; border.color: Theme.accent; border.width: 1\n" +
                                              "       Text { anchors.centerIn: parent; text: \"Hi!\"; color: Theme.text }\n" +
                                              "     }\n" +
                                              "   }\n\n" +
                                              "4. Click 'Refresh' and toggle your mod ON!\n" +
                                              "   Full guide: ~/nocturnal/MODS.md"
                                    }
                                }
                            }
                        }

                        // TAB 5: ABOUT & UPDATES
                        Column {
                            visible: root.activeTab === "about"
                            anchors.fill: parent; spacing: 12

                            Row {
                                spacing: 14
                                MoonLogo { width: 52; height: 52; anchors.verticalCenter: parent.verticalCenter }
                                Column {
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 2
                                    Text { text: Theme.lightMode ? "Daylight Shell" : "Nocturnal Shell"; color: Theme.accent; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 22; font.bold: true }
                                    Text { text: "Made by rig • Built off Hyprland"; color: Theme.textMuted; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12 }
                                }
                            }

                            Rectangle {
                                width: parent.width
                                height: 74
                                radius: 12
                                color: Theme.surface
                                border.width: 1
                                border.color: Theme.accent

                                Row {
                                    anchors.fill: parent
                                    anchors.margins: 14
                                    spacing: 14

                                    Rectangle {
                                        width: 44; height: 44; radius: 10
                                        color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.2)
                                        anchors.verticalCenter: parent.verticalCenter
                                        Text {
                                            anchors.centerIn: parent
                                            text: Theme.lightMode ? "\uf185" : "\uf186"
                                            color: Theme.accent
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 20
                                        }
                                    }

                                    Column {
                                        width: parent.width - 170
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 3
                                        Text {
                                            text: "Version v" + root.localVer
                                            color: Theme.text
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 15
                                            font.bold: true
                                        }
                                        Text {
                                            text: "Codename: \"" + root.codename + "\""
                                            color: Theme.accent
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 12
                                            font.bold: true
                                        }
                                    }

                                    Rectangle {
                                        width: 96; height: 28; radius: 14
                                        anchors.verticalCenter: parent.verticalCenter
                                        color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)
                                        border.width: 1; border.color: Theme.accent
                                        Text {
                                            anchors.centerIn: parent
                                            text: Theme.lightMode ? "Daylight" : "Nocturnal"
                                            color: Theme.accent
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 11
                                            font.bold: true
                                        }
                                    }
                                }
                            }

                            Rectangle { width: parent.width; height: 1; color: Theme.border }
                            Column {
                                spacing: 5
                                Text { text: "Compositor: Hyprland (Lua)"; color: Theme.textMuted; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 13 }
                                Text { text: "Shell UI:   Quickshell (QML)"; color: Theme.textMuted; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 13 }
                                Text { text: "OS:         " + root.osPretty; color: Theme.textMuted; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 13 }
                            }
                            Row {
                                spacing: 10
                                Rectangle { width: 170; height: 34; radius: 8; color: Theme.surface; border.width: 1; border.color: Theme.accent; Text { anchors.centerIn: parent; text: "Check for Updates"; color: Theme.text; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12 } MouseArea { anchors.fill: parent; onClicked: { root.updateMsg = "Checking..."; checkUpdProc.running = true } } }
                                Rectangle { visible: root.remoteVer !== "" && root.remoteVer !== root.localVer; width: 130; height: 34; radius: 8; color: Theme.accent; Text { anchors.centerIn: parent; text: "Update Now"; color: Theme.lightMode ? "#ffffff" : "#12131a"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12; font.bold: true } MouseArea { anchors.fill: parent; onClicked: { root.open = false; Quickshell.execDetached(["quickshell", "ipc", "-p", root.homeDir + "/nocturnal/quickshell/shell.qml", "call", "updater", "start", root.remoteVer]) } } }
                            }
                            Row {
                                spacing: 10
                                Rectangle {
                                    width: 170; height: 32; radius: 8; color: Theme.surface; border.width: 1; border.color: Theme.border
                                    Text { anchors.centerIn: parent; text: "Reinstall / Repair"; color: Theme.text; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11 }
                                    MouseArea { anchors.fill: parent; onClicked: { root.open = false; Quickshell.execDetached(["quickshell", "ipc", "-p", root.homeDir + "/nocturnal/quickshell/shell.qml", "call", "updater", "reinstall"]) } }
                                }
                                Rectangle {
                                    width: 185; height: 32; radius: 8; color: Theme.surface; border.width: 1; border.color: Theme.border
                                    Text { anchors.centerIn: parent; text: "Downgrade (Previous)"; color: Theme.textMuted; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11 }
                                    MouseArea { anchors.fill: parent; onClicked: { root.open = false; Quickshell.execDetached(["quickshell", "ipc", "-p", root.homeDir + "/nocturnal/quickshell/shell.qml", "call", "updater", "rollback"]) } }
                                }
                            }
                            Text { visible: root.updateMsg !== ""; text: root.updateMsg; color: Theme.textMuted; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12 }
                        }
                    }
                }
            }
        }
    }
}
