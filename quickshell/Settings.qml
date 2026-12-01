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
            radius: Theme.panelRadius
            color: Theme.panelBg
            border.width: Theme.borderWidth
            border.color: Theme.border

            opacity: root.open ? 1 : 0
            scale: root.open ? 1.0 : 0.94
            Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }

            Row {
                anchors.fill: parent

                // LEFT ICON RAIL
                Rectangle {
                    width: Theme.isM3 ? 74 : 56
                    height: parent.height
                    color: Theme.isM3 ? Theme.surfaceLow : Theme.surface
                    radius: Theme.panelRadius

                    Column {
                        anchors.top: parent.top
                        anchors.topMargin: 16
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: Theme.isM3 ? 12 : 10

                        Repeater {
                            model: [
                                { id: "home",      icon: "\uf015", label: "Home" },
                                { id: "themes",    icon: "\uf1fc", label: "Themes" },
                                { id: "wallpaper", icon: "\uf03e", label: "Wall" },
                                { id: "position",  icon: "\uf009", label: "Layout" },
                                { id: "mods",      icon: "\uf12e", label: "Mods" },
                                { id: "about",     icon: "\uf05a", label: "About" }
                            ]

                            Item {
                                required property var modelData
                                readonly property bool active: root.activeTab === modelData.id
                                width: Theme.isM3 ? 62 : 38
                                height: Theme.isM3 ? 50 : 38

                                Column {
                                    anchors.centerIn: parent
                                    spacing: 3

                                    Rectangle {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        width: Theme.isM3 ? 54 : 38
                                        height: Theme.isM3 ? 32 : 38
                                        radius: Theme.isM3 ? 16 : 10
                                        color: active
                                            ? (Theme.isM3 ? Theme.secondaryContainer : Theme.primary)
                                            : (railMouse.containsMouse ? (Theme.isM3 ? Theme.surfaceHigh : Theme.surface) : "transparent")
                                        Behavior on color { ColorAnimation { duration: 140 } }

                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.icon
                                            color: active
                                                ? (Theme.isM3 ? Theme.onSecondaryContainer : Theme.onPrimary)
                                                : Theme.textMuted
                                            font.family: Theme.monoFont
                                            font.pixelSize: 16
                                        }
                                    }

                                    Text {
                                        visible: Theme.isM3
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: modelData.label
                                        color: active ? Theme.text : Theme.textMuted
                                        font.family: Theme.uiFont
                                        font.pixelSize: 10
                                        font.bold: active
                                    }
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

                Rectangle { visible: !Theme.isM3; width: 1; height: parent.height; color: Theme.border }

                // MAIN CONTENT AREA
                Column {
                    width: parent.width - (Theme.isM3 ? 74 : 57)
                    height: parent.height
                    padding: 18
                    spacing: 12

                    // Top title + close
                    Row {
                        width: parent.width - 36
                        Text {
                            text: root.activeTab.charAt(0).toUpperCase() + root.activeTab.slice(1)
                            color: Theme.text
                            font.family: Theme.uiFont
                            font.pixelSize: Theme.isM3 ? 18 : 16
                            font.bold: true
                            width: parent.width - 28
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Rectangle {
                            width: 28; height: 28; radius: 14
                            color: closeMouse.containsMouse ? (Theme.isM3 ? Theme.surfaceHigh : Theme.surface) : "transparent"
                            Text {
                                anchors.centerIn: parent
                                text: "✕"
                                color: Theme.textMuted
                                font.family: Theme.uiFont
                                font.pixelSize: 15
                            }
                            MouseArea { id: closeMouse; anchors.fill: parent; hoverEnabled: true; onClicked: root.open = false }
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
                                radius: Theme.cardRadius
                                color: Theme.isM3 ? Theme.surfaceMid : Theme.surface
                                border.width: Theme.borderWidth; border.color: Theme.border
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
                                        color: Theme.primaryContainer
                                        border.width: Theme.isM3 ? 0 : 2; border.color: Theme.primary
                                        MoonLogo { anchors.centerIn: parent; width: 54; height: 54 }
                                    }

                                    Column {
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 4
                                        Text { text: root.userHost.toUpperCase(); color: Theme.text; font.family: Theme.uiFont; font.pixelSize: 18; font.bold: true }
                                        Text { text: (Theme.lightMode ? "Daylight Shell" : "Nocturnal Shell") + " v" + root.localVer + " (" + root.codename + ")"; color: Theme.primary; font.family: Theme.uiFont; font.pixelSize: 12; font.bold: true }
                                        Text { text: "Uptime - " + root.uptimeStr; color: Theme.textMuted; font.family: Theme.uiFont; font.pixelSize: 11 }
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
                                        width: parent.width; height: 130; radius: Theme.cardRadius; color: Theme.isM3 ? Theme.surfaceMid : Theme.surface; border.width: Theme.borderWidth; border.color: Theme.border
                                        Row {
                                            anchors.fill: parent; anchors.margins: 12; spacing: 12
                                            Rectangle {
                                                width: 84; height: 84; radius: Theme.isM3 ? 16 : 10; color: Theme.isM3 ? Theme.surfaceHigh : Theme.surface; clip: true; anchors.verticalCenter: parent.verticalCenter
                                                Image { anchors.fill: parent; source: root.player && root.player.trackArtUrl ? root.player.trackArtUrl : ""; fillMode: Image.PreserveAspectCrop; visible: source !== "" }
                                                Text { anchors.centerIn: parent; text: "\uf001"; color: Theme.textMuted; font.family: Theme.monoFont; font.pixelSize: 22; visible: !root.player || !root.player.trackArtUrl }
                                            }
                                            Column {
                                                width: parent.width - 96; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                                                Text { width: parent.width; text: root.player && root.player.trackTitle ? root.player.trackTitle : "Nothing playing"; color: Theme.text; font.family: Theme.uiFont; font.pixelSize: 13; font.bold: true; elide: Text.ElideRight }
                                                Text { width: parent.width; text: root.player && root.player.trackArtist ? root.player.trackArtist : "No artist"; color: Theme.textMuted; font.family: Theme.uiFont; font.pixelSize: 11; elide: Text.ElideRight }
                                                Row {
                                                    spacing: 12
                                                    Text { text: "\uf048"; color: Theme.textMuted; font.family: Theme.monoFont; font.pixelSize: 13; MouseArea { anchors.fill: parent; onClicked: if (root.player && root.player.canGoPrevious) root.player.previous() } }
                                                    Text { text: root.player && root.player.isPlaying ? "\uf04c" : "\uf04b"; color: Theme.primary; font.family: Theme.monoFont; font.pixelSize: 13; MouseArea { anchors.fill: parent; onClicked: if (root.player && root.player.canTogglePlaying) root.player.togglePlaying() } }
                                                    Text { text: "\uf051"; color: Theme.textMuted; font.family: Theme.monoFont; font.pixelSize: 13; MouseArea { anchors.fill: parent; onClicked: if (root.player && root.player.canGoNext) root.player.next() } }
                                                }
                                            }
                                        }
                                    }

                                    Rectangle {
                                        width: parent.width; height: parent.height - 140; radius: Theme.cardRadius; color: Theme.isM3 ? Theme.surfaceMid : Theme.surface; border.width: Theme.borderWidth; border.color: Theme.border
                                        Row {
                                            anchors.centerIn: parent; spacing: 14
                                            Row {
                                                anchors.verticalCenter: parent.verticalCenter
                                                spacing: 5
                                                Text { text: Theme.formatClock(clock.date, Theme.use24h, false); color: Theme.text; font.family: Theme.uiFont; font.pixelSize: 28; font.bold: true; anchors.baseline: ampmHome.baseline }
                                                Text { id: ampmHome; visible: !Theme.use24h; text: Theme.formatAmPm(clock.date); color: Theme.tertiary; font.family: Theme.uiFont; font.pixelSize: 12; font.bold: true }
                                            }
                                            Column {
                                                anchors.verticalCenter: parent.verticalCenter
                                                Text { text: Qt.formatDateTime(clock.date, "dddd"); color: Theme.primary; font.family: Theme.uiFont; font.pixelSize: 12; font.bold: true }
                                                Text { text: Qt.formatDateTime(clock.date, "MMM d, yyyy"); color: Theme.textMuted; font.family: Theme.uiFont; font.pixelSize: 11 }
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
                                        width: (parent.width - 8) / 2; height: (parent.height - 24) / 4; radius: Theme.isM3 ? 20 : 12
                                        color: Theme.lightMode ? Theme.primaryContainer : (Theme.isM3 ? Theme.surfaceHigh : Theme.surface)
                                        border.width: Theme.isM3 ? 0 : 1; border.color: Theme.primary
                                        Column { anchors.centerIn: parent; spacing: 2; Text { anchors.horizontalCenter: parent.horizontalCenter; text: Theme.lightMode ? "\uf185" : "\uf186"; color: Theme.lightMode && Theme.isM3 ? Theme.onPrimaryContainer : Theme.primary; font.family: Theme.monoFont; font.pixelSize: 16 } Text { anchors.horizontalCenter: parent.horizontalCenter; text: Theme.lightMode ? "Daylight" : "Nocturnal"; color: Theme.lightMode && Theme.isM3 ? Theme.onPrimaryContainer : Theme.text; font.family: Theme.uiFont; font.pixelSize: 11 } }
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
                                        width: (parent.width - 8) / 2; height: (parent.height - 24) / 4; radius: Theme.isM3 ? 20 : 12
                                        color: Theme.liquidGlass ? Theme.primaryContainer : (Theme.isM3 ? Theme.surfaceHigh : Theme.surface)
                                        border.width: Theme.isM3 ? 0 : (Theme.liquidGlass ? 1 : 0); border.color: Theme.primary
                                        Column { anchors.centerIn: parent; spacing: 2; Text { anchors.horizontalCenter: parent.horizontalCenter; text: "\uf043"; color: Theme.liquidGlass ? (Theme.isM3 ? Theme.onPrimaryContainer : Theme.primary) : Theme.textMuted; font.family: Theme.monoFont; font.pixelSize: 16 } Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Liquid Glass"; color: Theme.liquidGlass && Theme.isM3 ? Theme.onPrimaryContainer : Theme.text; font.family: Theme.uiFont; font.pixelSize: 11 } }
                                        MouseArea { anchors.fill: parent; onClicked: { Theme.liquidGlass = !Theme.liquidGlass; Theme.save() } }
                                    }

                                    Rectangle {
                                        width: (parent.width - 8) / 2; height: (parent.height - 24) / 4; radius: Theme.isM3 ? 20 : 12
                                        color: Theme.weatherEffects ? Theme.primaryContainer : (Theme.isM3 ? Theme.surfaceHigh : Theme.surface)
                                        border.width: Theme.isM3 ? 0 : (Theme.weatherEffects ? 1 : 0); border.color: Theme.primary
                                        Column { anchors.centerIn: parent; spacing: 2; Text { anchors.horizontalCenter: parent.horizontalCenter; text: "\uf0c2"; color: Theme.weatherEffects ? (Theme.isM3 ? Theme.onPrimaryContainer : Theme.primary) : Theme.textMuted; font.family: Theme.monoFont; font.pixelSize: 16 } Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Weather FX"; color: Theme.weatherEffects && Theme.isM3 ? Theme.onPrimaryContainer : Theme.text; font.family: Theme.uiFont; font.pixelSize: 11 } }
                                        MouseArea { anchors.fill: parent; onClicked: { Theme.weatherEffects = !Theme.weatherEffects; Theme.save() } }
                                    }

                                    Rectangle {
                                        width: (parent.width - 8) / 2; height: (parent.height - 24) / 4; radius: Theme.isM3 ? 20 : 12
                                        color: Theme.fastfetchLogo ? Theme.primaryContainer : (Theme.isM3 ? Theme.surfaceHigh : Theme.surface)
                                        border.width: Theme.isM3 ? 0 : (Theme.fastfetchLogo ? 1 : 0); border.color: Theme.primary
                                        Column { anchors.centerIn: parent; spacing: 2; Text { anchors.horizontalCenter: parent.horizontalCenter; text: "\uf120"; color: Theme.fastfetchLogo ? (Theme.isM3 ? Theme.onPrimaryContainer : Theme.primary) : Theme.textMuted; font.family: Theme.monoFont; font.pixelSize: 16 } Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Fastfetch"; color: Theme.fastfetchLogo && Theme.isM3 ? Theme.onPrimaryContainer : Theme.text; font.family: Theme.uiFont; font.pixelSize: 11 } }
                                        MouseArea { anchors.fill: parent; onClicked: { Theme.fastfetchLogo = !Theme.fastfetchLogo; Theme.save() } }
                                    }

                                    Rectangle {
                                        width: (parent.width - 8) / 2; height: (parent.height - 24) / 4; radius: Theme.isM3 ? 20 : 12
                                        color: Theme.dockEnabled ? Theme.primaryContainer : (Theme.isM3 ? Theme.surfaceHigh : Theme.surface)
                                        border.width: Theme.isM3 ? 0 : (Theme.dockEnabled ? 1 : 0); border.color: Theme.primary
                                        Column { anchors.centerIn: parent; spacing: 2; Text { anchors.horizontalCenter: parent.horizontalCenter; text: "\uf0c9"; color: Theme.dockEnabled ? (Theme.isM3 ? Theme.onPrimaryContainer : Theme.primary) : Theme.textMuted; font.family: Theme.monoFont; font.pixelSize: 16 } Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Dock"; color: Theme.dockEnabled && Theme.isM3 ? Theme.onPrimaryContainer : Theme.text; font.family: Theme.uiFont; font.pixelSize: 11 } }
                                        MouseArea { anchors.fill: parent; onClicked: { Theme.dockEnabled = !Theme.dockEnabled; Theme.save() } }
                                    }

                                    Rectangle {
                                        width: (parent.width - 8) / 2; height: (parent.height - 24) / 4; radius: Theme.isM3 ? 20 : 12
                                        color: Theme.widgetsEnabled ? Theme.primaryContainer : (Theme.isM3 ? Theme.surfaceHigh : Theme.surface)
                                        border.width: Theme.isM3 ? 0 : (Theme.widgetsEnabled ? 1 : 0); border.color: Theme.primary
                                        Column { anchors.centerIn: parent; spacing: 2; Text { anchors.horizontalCenter: parent.horizontalCenter; text: "\uf009"; color: Theme.widgetsEnabled ? (Theme.isM3 ? Theme.onPrimaryContainer : Theme.primary) : Theme.textMuted; font.family: Theme.monoFont; font.pixelSize: 16 } Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Widgets"; color: Theme.widgetsEnabled && Theme.isM3 ? Theme.onPrimaryContainer : Theme.text; font.family: Theme.uiFont; font.pixelSize: 11 } }
                                        MouseArea { anchors.fill: parent; onClicked: { Theme.widgetsEnabled = !Theme.widgetsEnabled; Theme.save() } }
                                    }

                                    Rectangle {
                                        width: (parent.width - 8) / 2; height: (parent.height - 24) / 4; radius: Theme.isM3 ? 20 : 12
                                        color: Theme.cavaEnabled ? Theme.primaryContainer : (Theme.isM3 ? Theme.surfaceHigh : Theme.surface)
                                        border.width: Theme.isM3 ? 0 : (Theme.cavaEnabled ? 1 : 0); border.color: Theme.primary
                                        Column { anchors.centerIn: parent; spacing: 2; Text { anchors.horizontalCenter: parent.horizontalCenter; text: "\uf001"; color: Theme.cavaEnabled ? (Theme.isM3 ? Theme.onPrimaryContainer : Theme.primary) : Theme.textMuted; font.family: Theme.monoFont; font.pixelSize: 16 } Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Cava"; color: Theme.cavaEnabled && Theme.isM3 ? Theme.onPrimaryContainer : Theme.text; font.family: Theme.uiFont; font.pixelSize: 11 } }
                                        MouseArea { anchors.fill: parent; onClicked: { Theme.cavaEnabled = !Theme.cavaEnabled; Theme.save() } }
                                    }

                                    Rectangle {
                                        width: (parent.width - 8) / 2; height: (parent.height - 24) / 4; radius: Theme.isM3 ? 20 : 12
                                        color: Theme.blurEnabled ? Theme.primaryContainer : (Theme.isM3 ? Theme.surfaceHigh : Theme.surface)
                                        border.width: Theme.isM3 ? 0 : (Theme.blurEnabled ? 1 : 0); border.color: Theme.primary
                                        Column { anchors.centerIn: parent; spacing: 2; Text { anchors.horizontalCenter: parent.horizontalCenter; text: "\uf0d0"; color: Theme.blurEnabled ? (Theme.isM3 ? Theme.onPrimaryContainer : Theme.primary) : Theme.textMuted; font.family: Theme.monoFont; font.pixelSize: 16 } Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Blur"; color: Theme.blurEnabled && Theme.isM3 ? Theme.onPrimaryContainer : Theme.text; font.family: Theme.uiFont; font.pixelSize: 11 } }
                                        MouseArea { anchors.fill: parent; onClicked: { Theme.blurEnabled = !Theme.blurEnabled; Theme.save() } }
                                    }
                                }
                            }
                        }

                        // TAB 1: THEMES
                        Column {
                            visible: root.activeTab === "themes"
                            anchors.fill: parent; spacing: 10

                            Text { text: Theme.isM3 ? "Theme type" : "THEME TYPE"; color: Theme.primary; font.family: Theme.uiFont; font.pixelSize: 11; font.bold: true }
                            Row {
                                width: parent.width
                                spacing: 10
                                Repeater {
                                    model: [
                                        { id: "nocturnal", title: "Normal Nocturnal", sub: "Classic glass & mono", icon: "\uf186" },
                                        { id: "material3", title: "Material Design 3", sub: "Material You tonal & pills", icon: "\uf53f" }
                                    ]
                                    Rectangle {
                                        required property var modelData
                                        readonly property bool selected: Theme.themeStyle === modelData.id
                                        width: (parent.width - 10) / 2
                                        height: 54
                                        radius: Theme.isM3 ? 20 : 12
                                        color: selected ? Theme.primaryContainer : (Theme.isM3 ? Theme.surfaceHigh : Theme.surface)
                                        border.width: Theme.isM3 ? 0 : (selected ? 1 : 1)
                                        border.color: selected ? Theme.primary : Theme.border

                                        Row {
                                            anchors.fill: parent
                                            anchors.leftMargin: 12
                                            anchors.rightMargin: 12
                                            spacing: 10

                                            Rectangle {
                                                width: 32; height: 32; radius: 16
                                                anchors.verticalCenter: parent.verticalCenter
                                                color: selected ? Theme.primary : (Theme.isM3 ? Theme.surfaceHighest : Theme.panelBg)
                                                Text {
                                                    anchors.centerIn: parent
                                                    text: modelData.icon
                                                    color: selected ? Theme.onPrimary : Theme.textMuted
                                                    font.family: Theme.monoFont
                                                    font.pixelSize: 14
                                                }
                                            }

                                            Column {
                                                width: parent.width - 68
                                                anchors.verticalCenter: parent.verticalCenter
                                                spacing: 1
                                                Text {
                                                    text: modelData.title
                                                    color: selected && Theme.isM3 ? Theme.onPrimaryContainer : Theme.text
                                                    font.family: Theme.uiFont
                                                    font.pixelSize: 12
                                                    font.bold: true
                                                    elide: Text.ElideRight
                                                    width: parent.width
                                                }
                                                Text {
                                                    text: modelData.sub
                                                    color: selected && Theme.isM3 ? Theme.onPrimaryContainer : Theme.textMuted
                                                    font.family: Theme.uiFont
                                                    font.pixelSize: 10
                                                    elide: Text.ElideRight
                                                    width: parent.width
                                                }
                                            }

                                            Text {
                                                visible: selected
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: "✓"
                                                color: Theme.isM3 ? Theme.onPrimaryContainer : Theme.primary
                                                font.family: Theme.uiFont
                                                font.pixelSize: 14
                                                font.bold: true
                                            }
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            onClicked: { Theme.themeStyle = modelData.id; Theme.save() }
                                        }
                                    }
                                }
                            }

                            Text { text: Theme.isM3 ? "Color presets" : "PRESETS"; color: Theme.primary; font.family: Theme.uiFont; font.pixelSize: 11; font.bold: true }
                            Row {
                                width: parent.width; spacing: 8
                                Repeater {
                                    model: root.themePresets
                                    Rectangle {
                                        required property var modelData
                                        readonly property bool selected: Theme.themePreset === modelData.name
                                        width: (parent.width - 32) / 5; height: 42; radius: Theme.isM3 ? 21 : 10
                                        color: selected ? Theme.primaryContainer : (Theme.isM3 ? Theme.surfaceHigh : Theme.surface)
                                        border.width: Theme.isM3 ? 0 : (selected ? 1 : 0); border.color: Theme.primary
                                        Row {
                                            anchors.centerIn: parent; spacing: 7
                                            Rectangle { width: 14; height: 14; radius: 7; color: modelData.accent; anchors.verticalCenter: parent.verticalCenter }
                                            Text { text: modelData.name; color: selected && Theme.isM3 ? Theme.onPrimaryContainer : Theme.text; font.family: Theme.uiFont; font.pixelSize: 11; font.bold: selected; anchors.verticalCenter: parent.verticalCenter }
                                        }
                                        MouseArea { anchors.fill: parent; onClicked: { Theme.themePreset = modelData.name; Theme.accent = modelData.accent; Theme.save() } }
                                    }
                                }
                            }

                            Text { text: Theme.isM3 ? "Transparency, glass & weather" : "TRANSPARENCY, GLASS & WEATHER"; color: Theme.primary; font.family: Theme.uiFont; font.pixelSize: 11; font.bold: true }
                            Row {
                                spacing: 8
                                Repeater {
                                    model: [{ label: "50%", val: 0.50 }, { label: "70%", val: 0.70 }, { label: "85%", val: 0.85 }, { label: "100%", val: 1.00 }]
                                    Rectangle {
                                        required property var modelData
                                        readonly property bool selected: Math.abs(Theme.panelOpacity - modelData.val) < 0.05
                                        width: 68; height: 34; radius: Theme.isM3 ? height / 2 : 8
                                        color: selected ? Theme.primaryContainer : (Theme.isM3 ? Theme.surfaceHigh : Theme.surface)
                                        border.width: Theme.isM3 ? 0 : (selected ? 1 : 0); border.color: Theme.primary
                                        Text { anchors.centerIn: parent; text: modelData.label; color: selected && Theme.isM3 ? Theme.onPrimaryContainer : Theme.text; font.family: Theme.uiFont; font.pixelSize: 11; font.bold: selected }
                                        MouseArea { anchors.fill: parent; onClicked: { Theme.panelOpacity = modelData.val; Theme.save() } }
                                    }
                                }
                                Rectangle {
                                    width: 124; height: 34; radius: Theme.isM3 ? height / 2 : 8
                                    color: Theme.liquidGlass ? Theme.primaryContainer : (Theme.isM3 ? Theme.surfaceHigh : Theme.surface)
                                    border.width: Theme.isM3 ? 0 : (Theme.liquidGlass ? 1 : 0); border.color: Theme.primary
                                    Text { anchors.centerIn: parent; text: Theme.liquidGlass ? "Liquid Glass: ON" : "Liquid Glass"; color: Theme.liquidGlass && Theme.isM3 ? Theme.onPrimaryContainer : Theme.text; font.family: Theme.uiFont; font.pixelSize: 11; font.bold: Theme.liquidGlass }
                                    MouseArea { anchors.fill: parent; onClicked: { Theme.liquidGlass = !Theme.liquidGlass; Theme.save() } }
                                }
                                Rectangle {
                                    width: 116; height: 34; radius: Theme.isM3 ? height / 2 : 8
                                    color: Theme.weatherEffects ? Theme.primaryContainer : (Theme.isM3 ? Theme.surfaceHigh : Theme.surface)
                                    border.width: Theme.isM3 ? 0 : (Theme.weatherEffects ? 1 : 0); border.color: Theme.primary
                                    Text { anchors.centerIn: parent; text: Theme.weatherEffects ? "Weather FX: ON" : "Weather FX"; color: Theme.weatherEffects && Theme.isM3 ? Theme.onPrimaryContainer : Theme.text; font.family: Theme.uiFont; font.pixelSize: 11; font.bold: Theme.weatherEffects }
                                    MouseArea { anchors.fill: parent; onClicked: { Theme.weatherEffects = !Theme.weatherEffects; Theme.save() } }
                                }
                            }
                            Row {
                                spacing: 8
                                Repeater {
                                    model: [{ label: "Square", val: 2 }, { label: "Soft", val: 10 }, { label: "Round", val: 18 }, { label: "Pill", val: 24 }]
                                    Rectangle {
                                        required property var modelData
                                        readonly property bool selected: Theme.shapeRadius === modelData.val
                                        width: 78; height: 34; radius: Theme.isM3 ? height / 2 : Math.min(15, modelData.val)
                                        color: selected ? Theme.primaryContainer : (Theme.isM3 ? Theme.surfaceHigh : Theme.surface)
                                        border.width: Theme.isM3 ? 0 : (selected ? 1 : 0); border.color: Theme.primary
                                        Text { anchors.centerIn: parent; text: modelData.label; color: selected && Theme.isM3 ? Theme.onPrimaryContainer : Theme.text; font.family: Theme.uiFont; font.pixelSize: 11; font.bold: selected }
                                        MouseArea { anchors.fill: parent; onClicked: { Theme.shapeRadius = modelData.val; Theme.rounding = modelData.val; Theme.save(); Quickshell.execDetached(["hyprctl", "keyword", "decoration:rounding", String(modelData.val)]) } }
                                    }
                                }
                            }

                            Row {
                                spacing: 8
                                Rectangle {
                                    width: 96; height: 34; radius: Theme.isM3 ? height / 2 : 8
                                    color: !Theme.use24h ? Theme.primaryContainer : (Theme.isM3 ? Theme.surfaceHigh : Theme.surface)
                                    border.width: Theme.isM3 ? 0 : (!Theme.use24h ? 1 : 0); border.color: Theme.primary
                                    Text { anchors.centerIn: parent; text: (!Theme.use24h && Theme.isM3 ? "✓ " : "") + "12-Hour"; color: !Theme.use24h && Theme.isM3 ? Theme.onPrimaryContainer : Theme.text; font.family: Theme.uiFont; font.pixelSize: 11; font.bold: !Theme.use24h }
                                    MouseArea { anchors.fill: parent; onClicked: { Theme.use24h = false; Theme.save() } }
                                }
                                Rectangle {
                                    width: 96; height: 34; radius: Theme.isM3 ? height / 2 : 8
                                    color: Theme.use24h ? Theme.primaryContainer : (Theme.isM3 ? Theme.surfaceHigh : Theme.surface)
                                    border.width: Theme.isM3 ? 0 : (Theme.use24h ? 1 : 0); border.color: Theme.primary
                                    Text { anchors.centerIn: parent; text: (Theme.use24h && Theme.isM3 ? "✓ " : "") + "24-Hour"; color: Theme.use24h && Theme.isM3 ? Theme.onPrimaryContainer : Theme.text; font.family: Theme.uiFont; font.pixelSize: 11; font.bold: Theme.use24h }
                                    MouseArea { anchors.fill: parent; onClicked: { Theme.use24h = true; Theme.save() } }
                                }
                                Repeater {
                                    model: [75, 85, 100]
                                    Rectangle {
                                        required property int modelData
                                        readonly property bool selected: Theme.volumeLimit === modelData
                                        width: 72; height: 34; radius: Theme.isM3 ? height / 2 : 8
                                        color: selected ? Theme.primaryContainer : (Theme.isM3 ? Theme.surfaceHigh : Theme.surface)
                                        border.width: Theme.isM3 ? 0 : (selected ? 1 : 0); border.color: Theme.primary
                                        Text { anchors.centerIn: parent; text: "Max " + modelData + "%"; color: selected && Theme.isM3 ? Theme.onPrimaryContainer : Theme.text; font.family: Theme.uiFont; font.pixelSize: 11; font.bold: selected }
                                        MouseArea { anchors.fill: parent; onClicked: { Theme.volumeLimit = modelData; Theme.save() } }
                                    }
                                }
                            }
                        }

                        // TAB 2: WALLPAPER
                        Column {
                            visible: root.activeTab === "wallpaper"
                            anchors.fill: parent; spacing: 10
                            Row {
                                width: parent.width
                                Text { text: "Select Wallpaper"; color: Theme.textMuted; font.family: Theme.uiFont; font.pixelSize: 12; width: parent.width - 130; anchors.verticalCenter: parent.verticalCenter }
                                Rectangle { width: 130; height: 34; radius: Theme.isM3 ? height / 2 : 8; color: Theme.isM3 ? Theme.secondaryContainer : Theme.surface; border.width: Theme.isM3 ? 0 : 1; border.color: Theme.primary; Text { anchors.centerIn: parent; text: "Browse File..."; color: Theme.isM3 ? Theme.onSecondaryContainer : Theme.text; font.family: Theme.uiFont; font.pixelSize: 12; font.bold: Theme.isM3 } MouseArea { anchors.fill: parent; onClicked: browseWallProc.running = true } }
                            }
                            GridView {
                                width: parent.width; height: parent.height - 44; cellWidth: 162; cellHeight: 102; clip: true; model: root.wallpapers
                                delegate: Rectangle {
                                    required property string modelData
                                    width: 154; height: 94; radius: Theme.isM3 ? 16 : 10; color: Theme.isM3 ? Theme.surfaceMid : Theme.surface; border.width: Theme.wallpaper === modelData ? 2 : Theme.borderWidth; border.color: Theme.wallpaper === modelData ? Theme.primary : Theme.border; clip: true
                                    Image { anchors.fill: parent; anchors.margins: 2; source: "file://" + (modelData.indexOf("/") === 0 ? modelData : root.homeDir + "/nocturnal/wallpapers/" + modelData); fillMode: Image.PreserveAspectCrop; asynchronous: true }
                                    MouseArea { anchors.fill: parent; onClicked: root.applyWallpaper(modelData) }
                                }
                            }
                        }

                        // TAB 3: POSITION & WIDGETS
                        Column {
                            visible: root.activeTab === "position"
                            anchors.fill: parent; spacing: 10

                            Text { text: Theme.isM3 ? "Widgets & dock" : "WIDGETS & DOCK"; color: Theme.primary; font.family: Theme.uiFont; font.pixelSize: 11; font.bold: true }
                            Row {
                                spacing: 6
                                Repeater {
                                    model: [{ label: "Clock", key: "widgetClock" }, { label: "Analog", key: "widgetAnalog" }, { label: "Music", key: "widgetMusic" }, { label: "Sound", key: "widgetSound" }, { label: "Photo", key: "widgetPhoto" }, { label: "Quote", key: "widgetQuote" }]
                                    Rectangle { required property var modelData; width: 68; height: 32; radius: Theme.isM3 ? height / 2 : 8; color: Theme[modelData.key] ? Theme.primaryContainer : (Theme.isM3 ? Theme.surfaceHigh : Theme.surface); border.width: Theme.isM3 ? 0 : (Theme[modelData.key] ? 1 : 0); border.color: Theme.primary; Text { anchors.centerIn: parent; text: modelData.label; color: Theme[modelData.key] && Theme.isM3 ? Theme.onPrimaryContainer : Theme.text; font.family: Theme.uiFont; font.pixelSize: 11 } MouseArea { anchors.fill: parent; onClicked: { Theme[modelData.key] = !Theme[modelData.key]; Theme.save() } } }
                                }
                                Rectangle { width: 64; height: 32; radius: Theme.isM3 ? height / 2 : 8; color: Theme.isM3 ? Theme.surfaceHigh : Theme.surface; Text { anchors.centerIn: parent; text: "Reset"; color: Theme.primary; font.family: Theme.uiFont; font.pixelSize: 11; font.bold: Theme.isM3 } MouseArea { anchors.fill: parent; onClicked: Quickshell.execDetached(["quickshell", "ipc", "-p", root.homeDir + "/nocturnal/quickshell/shell.qml", "call", "widgets", "reset"]) } }
                            }
                            Row {
                                spacing: 8
                                Rectangle { width: 106; height: 32; radius: Theme.isM3 ? height / 2 : 8; color: Theme.dockEnabled ? Theme.primaryContainer : (Theme.isM3 ? Theme.surfaceHigh : Theme.surface); border.width: Theme.isM3 ? 0 : (Theme.dockEnabled ? 1 : 0); border.color: Theme.primary; Text { anchors.centerIn: parent; text: Theme.dockEnabled ? "Dock: ON" : "Dock: OFF"; color: Theme.dockEnabled && Theme.isM3 ? Theme.onPrimaryContainer : Theme.text; font.family: Theme.uiFont; font.pixelSize: 11 } MouseArea { anchors.fill: parent; onClicked: { Theme.dockEnabled = !Theme.dockEnabled; Theme.save() } } }
                                Rectangle { width: 136; height: 32; radius: Theme.isM3 ? height / 2 : 8; color: Theme.dockAutoHide ? Theme.primaryContainer : (Theme.isM3 ? Theme.surfaceHigh : Theme.surface); border.width: Theme.isM3 ? 0 : (Theme.dockAutoHide ? 1 : 0); border.color: Theme.primary; Text { anchors.centerIn: parent; text: Theme.dockAutoHide ? "AutoHide: ON" : "AutoHide: OFF"; color: Theme.dockAutoHide && Theme.isM3 ? Theme.onPrimaryContainer : Theme.text; font.family: Theme.uiFont; font.pixelSize: 11 } MouseArea { anchors.fill: parent; onClicked: { Theme.dockAutoHide = !Theme.dockAutoHide; Theme.save() } } }
                                Rectangle { width: 118; height: 32; radius: Theme.isM3 ? height / 2 : 8; color: Theme.isM3 ? Theme.secondaryContainer : Theme.surface; border.width: Theme.isM3 ? 0 : 1; border.color: Theme.primary; Text { anchors.centerIn: parent; text: "Refresh Dock"; color: Theme.isM3 ? Theme.onSecondaryContainer : Theme.primary; font.family: Theme.uiFont; font.pixelSize: 11; font.bold: true } MouseArea { anchors.fill: parent; onClicked: Quickshell.execDetached(["quickshell", "ipc", "-p", root.homeDir + "/nocturnal/quickshell/shell.qml", "call", "dock", "refresh"]) } }
                                Rectangle { width: 102; height: 32; radius: Theme.isM3 ? height / 2 : 8; color: Theme.cavaEnabled ? Theme.primaryContainer : (Theme.isM3 ? Theme.surfaceHigh : Theme.surface); border.width: Theme.isM3 ? 0 : (Theme.cavaEnabled ? 1 : 0); border.color: Theme.primary; Text { anchors.centerIn: parent; text: Theme.cavaEnabled ? "Cava: ON" : "Cava: OFF"; color: Theme.cavaEnabled && Theme.isM3 ? Theme.onPrimaryContainer : Theme.text; font.family: Theme.uiFont; font.pixelSize: 11 } MouseArea { anchors.fill: parent; onClicked: { Theme.cavaEnabled = !Theme.cavaEnabled; Theme.save() } } }
                            }

                            Text { text: Theme.isM3 ? "Bar position" : "BAR POSITION"; color: Theme.primary; font.family: Theme.uiFont; font.pixelSize: 11; font.bold: true }
                            Row {
                                spacing: 8
                                Repeater { model: ["top", "bottom", "left", "right"]; Rectangle { required property string modelData; width: 88; height: 34; radius: Theme.isM3 ? height / 2 : 8; color: Theme.barPosition === modelData ? Theme.primaryContainer : (Theme.isM3 ? Theme.surfaceHigh : Theme.surface); border.width: Theme.isM3 ? 0 : (Theme.barPosition === modelData ? 1 : 0); border.color: Theme.primary; Text { anchors.centerIn: parent; text: modelData.charAt(0).toUpperCase() + modelData.slice(1); color: Theme.barPosition === modelData && Theme.isM3 ? Theme.onPrimaryContainer : Theme.text; font.family: Theme.uiFont; font.pixelSize: 12 } MouseArea { anchors.fill: parent; onClicked: { Theme.barPosition = modelData; Theme.save() } } } }
                            }

                            Text { text: Theme.isM3 ? "Dock position" : "DOCK POSITION"; color: Theme.primary; font.family: Theme.uiFont; font.pixelSize: 11; font.bold: true }
                            Row {
                                spacing: 10
                                Repeater { model: ["left", "middle", "right"]; Rectangle { required property string modelData; width: 110; height: 34; radius: Theme.isM3 ? height / 2 : 8; color: Theme.dockPosition === modelData ? Theme.primaryContainer : (Theme.isM3 ? Theme.surfaceHigh : Theme.surface); border.width: Theme.isM3 ? 0 : (Theme.dockPosition === modelData ? 1 : 0); border.color: Theme.primary; Text { anchors.centerIn: parent; text: modelData.charAt(0).toUpperCase() + modelData.slice(1); color: Theme.dockPosition === modelData && Theme.isM3 ? Theme.onPrimaryContainer : Theme.text; font.family: Theme.uiFont; font.pixelSize: 12 } MouseArea { anchors.fill: parent; onClicked: { Theme.dockPosition = modelData; Theme.save() } } } }
                            }

                            Text { text: Theme.isM3 ? "App chooser position" : "APP CHOOSER POSITION"; color: Theme.primary; font.family: Theme.uiFont; font.pixelSize: 11; font.bold: true }
                            Row {
                                spacing: 10
                                Repeater { model: ["left", "middle", "right"]; Rectangle { required property string modelData; width: 110; height: 34; radius: Theme.isM3 ? height / 2 : 8; color: Theme.launcherPosition === modelData ? Theme.primaryContainer : (Theme.isM3 ? Theme.surfaceHigh : Theme.surface); border.width: Theme.isM3 ? 0 : (Theme.launcherPosition === modelData ? 1 : 0); border.color: Theme.primary; Text { anchors.centerIn: parent; text: modelData.charAt(0).toUpperCase() + modelData.slice(1); color: Theme.launcherPosition === modelData && Theme.isM3 ? Theme.onPrimaryContainer : Theme.text; font.family: Theme.uiFont; font.pixelSize: 12 } MouseArea { anchors.fill: parent; onClicked: { Theme.launcherPosition = modelData; Theme.save() } } } }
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
                                    width: 116; height: 32; radius: Theme.isM3 ? height / 2 : 8; color: Theme.isM3 ? Theme.surfaceHigh : Theme.surface; border.width: Theme.borderWidth; border.color: Theme.border
                                    Text { anchors.centerIn: parent; text: "Open Folder"; color: Theme.text; font.family: Theme.uiFont; font.pixelSize: 11 }
                                    MouseArea { anchors.fill: parent; onClicked: Quickshell.execDetached(["sh", "-c", "mkdir -p \"$HOME/.config/nocturnal/mods\" && dolphin \"$HOME/.config/nocturnal/mods\""]) }
                                }
                                Rectangle {
                                    width: 122; height: 32; radius: Theme.isM3 ? height / 2 : 8; color: Theme.isM3 ? Theme.secondaryContainer : Theme.surface; border.width: Theme.borderWidth; border.color: Theme.border
                                    Text { anchors.centerIn: parent; text: "+ Sample Mod"; color: Theme.isM3 ? Theme.onSecondaryContainer : Theme.primary; font.family: Theme.uiFont; font.pixelSize: 11; font.bold: true }
                                    MouseArea { anchors.fill: parent; onClicked: sampleModProc.running = true }
                                }
                                Rectangle {
                                    width: 84; height: 32; radius: Theme.isM3 ? height / 2 : 8; color: Theme.isM3 ? Theme.surfaceHigh : Theme.surface; border.width: Theme.borderWidth; border.color: Theme.border
                                    Text { anchors.centerIn: parent; text: "Refresh"; color: Theme.text; font.family: Theme.uiFont; font.pixelSize: 11 }
                                    MouseArea { anchors.fill: parent; onClicked: modsListProc.running = true }
                                }
                                Rectangle {
                                    width: 146; height: 32; radius: Theme.isM3 ? height / 2 : 8
                                    color: root.showModGuide ? Theme.primaryContainer : (Theme.isM3 ? Theme.surfaceHigh : Theme.surface)
                                    border.width: Theme.isM3 ? 0 : 1; border.color: Theme.primary
                                    Text { anchors.centerIn: parent; text: root.showModGuide ? "Back to Mods" : "How to Make"; color: root.showModGuide && Theme.isM3 ? Theme.onPrimaryContainer : Theme.text; font.family: Theme.uiFont; font.pixelSize: 11; font.bold: true }
                                    MouseArea { anchors.fill: parent; onClicked: root.showModGuide = !root.showModGuide }
                                }
                            }

                            Item {
                                visible: !root.showModGuide
                                width: parent.width
                                height: parent.height - 44

                                Text {
                                    anchors.centerIn: parent
                                    visible: root.installedMods.length === 0
                                    horizontalAlignment: Text.AlignHCenter
                                    text: "No mods installed in ~/.config/nocturnal/mods\nClick '+ Sample Mod' to try one or 'How to Make' to build your own!"
                                    color: Theme.textMuted
                                    font.family: Theme.uiFont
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
                                        radius: Theme.itemRadius
                                        color: Theme.isM3 ? Theme.surfaceMid : Theme.surface
                                        border.width: Theme.isM3 ? 0 : 1
                                        border.color: enabled ? Theme.primary : Theme.border

                                        Row {
                                            anchors.fill: parent
                                            anchors.margins: 12
                                            spacing: 12

                                            Column {
                                                width: parent.width - 110
                                                anchors.verticalCenter: parent.verticalCenter
                                                spacing: 3
                                                Text { text: modelData.name + "  v" + modelData.version + "  ·  by " + modelData.author; color: Theme.text; font.family: Theme.uiFont; font.pixelSize: 12; font.bold: true; elide: Text.ElideRight; width: parent.width }
                                                Text { text: modelData.description || ("Folder: ~/.config/nocturnal/mods/" + modelData.id); color: Theme.textMuted; font.family: Theme.uiFont; font.pixelSize: 11; elide: Text.ElideRight; width: parent.width }
                                            }

                                            Rectangle {
                                                width: 90; height: 32; radius: Theme.isM3 ? height / 2 : 8
                                                anchors.verticalCenter: parent.verticalCenter
                                                color: enabled ? Theme.primary : (Theme.isM3 ? Theme.surfaceHigh : Theme.panelBg)
                                                border.width: Theme.isM3 ? 0 : 1; border.color: Theme.primary
                                                Text {
                                                    anchors.centerIn: parent
                                                    text: enabled ? "Enabled" : "Enable"
                                                    color: enabled ? Theme.onPrimary : Theme.text
                                                    font.family: Theme.uiFont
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
                                height: parent.height - 44
                                radius: Theme.cardRadius
                                color: Theme.isM3 ? Theme.surfaceMid : Theme.surface
                                border.width: Theme.borderWidth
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
                                        font.family: Theme.monoFont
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
                                    Text { text: Theme.lightMode ? "Daylight Shell" : "Nocturnal Shell"; color: Theme.primary; font.family: Theme.uiFont; font.pixelSize: 22; font.bold: true }
                                    Text { text: "Made by rig • Built off Hyprland"; color: Theme.textMuted; font.family: Theme.uiFont; font.pixelSize: 12 }
                                }
                            }

                            Rectangle {
                                width: parent.width
                                height: 74
                                radius: Theme.cardRadius
                                color: Theme.isM3 ? Theme.surfaceMid : Theme.surface
                                border.width: Theme.borderWidth
                                border.color: Theme.primary

                                Row {
                                    anchors.fill: parent
                                    anchors.margins: 14
                                    spacing: 14

                                    Rectangle {
                                        width: 44; height: 44; radius: Theme.isM3 ? 16 : 10
                                        color: Theme.primaryContainer
                                        anchors.verticalCenter: parent.verticalCenter
                                        Text {
                                            anchors.centerIn: parent
                                            text: Theme.lightMode ? "\uf185" : "\uf186"
                                            color: Theme.isM3 ? Theme.onPrimaryContainer : Theme.primary
                                            font.family: Theme.monoFont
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
                                            font.family: Theme.uiFont
                                            font.pixelSize: 15
                                            font.bold: true
                                        }
                                        Text {
                                            text: "Codename: \"" + root.codename + "\""
                                            color: Theme.primary
                                            font.family: Theme.uiFont
                                            font.pixelSize: 12
                                            font.bold: true
                                        }
                                    }

                                    Rectangle {
                                        width: 96; height: 28; radius: 14
                                        anchors.verticalCenter: parent.verticalCenter
                                        color: Theme.secondaryContainer
                                        border.width: Theme.isM3 ? 0 : 1; border.color: Theme.primary
                                        Text {
                                            anchors.centerIn: parent
                                            text: Theme.lightMode ? "Daylight" : "Nocturnal"
                                            color: Theme.isM3 ? Theme.onSecondaryContainer : Theme.primary
                                            font.family: Theme.uiFont
                                            font.pixelSize: 11
                                            font.bold: true
                                        }
                                    }
                                }
                            }

                            Rectangle { width: parent.width; height: 1; color: Theme.border }
                            Column {
                                spacing: 5
                                Text { text: "Compositor: Hyprland (Lua)"; color: Theme.textMuted; font.family: Theme.uiFont; font.pixelSize: 13 }
                                Text { text: "Shell UI:   Quickshell (QML)"; color: Theme.textMuted; font.family: Theme.uiFont; font.pixelSize: 13 }
                                Text { text: "OS:         " + root.osPretty; color: Theme.textMuted; font.family: Theme.uiFont; font.pixelSize: 13 }
                            }
                            Row {
                                spacing: 10
                                Rectangle { width: 170; height: 34; radius: Theme.isM3 ? height / 2 : 8; color: Theme.isM3 ? Theme.secondaryContainer : Theme.surface; border.width: Theme.isM3 ? 0 : 1; border.color: Theme.primary; Text { anchors.centerIn: parent; text: "Check for Updates"; color: Theme.isM3 ? Theme.onSecondaryContainer : Theme.text; font.family: Theme.uiFont; font.pixelSize: 12 } MouseArea { anchors.fill: parent; onClicked: { root.updateMsg = "Checking..."; checkUpdProc.running = true } } }
                                Rectangle { visible: root.remoteVer !== "" && root.remoteVer !== root.localVer; width: 130; height: 34; radius: Theme.isM3 ? height / 2 : 8; color: Theme.primary; Text { anchors.centerIn: parent; text: "Update Now"; color: Theme.onPrimary; font.family: Theme.uiFont; font.pixelSize: 12; font.bold: true } MouseArea { anchors.fill: parent; onClicked: { root.open = false; Quickshell.execDetached(["quickshell", "ipc", "-p", root.homeDir + "/nocturnal/quickshell/shell.qml", "call", "updater", "start", root.remoteVer]) } } }
                            }
                            Row {
                                spacing: 10
                                Rectangle {
                                    width: 170; height: 32; radius: Theme.isM3 ? height / 2 : 8; color: Theme.isM3 ? Theme.surfaceHigh : Theme.surface; border.width: Theme.borderWidth; border.color: Theme.border
                                    Text { anchors.centerIn: parent; text: "Reinstall / Repair"; color: Theme.text; font.family: Theme.uiFont; font.pixelSize: 11 }
                                    MouseArea { anchors.fill: parent; onClicked: { root.open = false; Quickshell.execDetached(["quickshell", "ipc", "-p", root.homeDir + "/nocturnal/quickshell/shell.qml", "call", "updater", "reinstall"]) } }
                                }
                                Rectangle {
                                    width: 185; height: 32; radius: Theme.isM3 ? height / 2 : 8; color: Theme.isM3 ? Theme.surfaceHigh : Theme.surface; border.width: Theme.borderWidth; border.color: Theme.border
                                    Text { anchors.centerIn: parent; text: "Downgrade (Previous)"; color: Theme.textMuted; font.family: Theme.uiFont; font.pixelSize: 11 }
                                    MouseArea { anchors.fill: parent; onClicked: { root.open = false; Quickshell.execDetached(["quickshell", "ipc", "-p", root.homeDir + "/nocturnal/quickshell/shell.qml", "call", "updater", "rollback"]) } }
                                }
                            }
                            Text { visible: root.updateMsg !== ""; text: root.updateMsg; color: Theme.textMuted; font.family: Theme.uiFont; font.pixelSize: 12 }
                        }
                    }
                }
            }
        }
    }
}
