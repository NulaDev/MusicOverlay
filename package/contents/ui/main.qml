import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    readonly property var cfg: Plasmoid.configuration
    readonly property string appVersion: (Plasmoid.metaData && Plasmoid.metaData.version) ? Plasmoid.metaData.version : "23.1"

    // ───────── player selection ─────────
    readonly property string playerName: (cfg.playerName || "").trim()
    readonly property var playerTerms: playerName.split(",").map(s => s.trim().toLowerCase()).filter(s => s.length > 0)

    // ───────── player state (filled from playerctl) ─────────
    property string status: ""      // "Playing" / "Paused" / "Stopped" / "" = no player
    property string playerId: ""
    property string artist: ""
    property string title: ""
    property string album: ""
    property string artUrl: ""
    property real position: 0       // microseconds
    property real length: 0         // microseconds
    readonly property bool hasPlayer: status !== ""
    readonly property bool isPlaying: status === "Playing"

    // running players: [{bus, identity, desktop, icon}]
    property var players: []
    // exact bus name of the chosen player; "" = let playerctl pick; null = configured player not running
    property var selectedBus: playerTerms.length > 0 ? null : ""
    readonly property var selectedInfo: {
        const want = playerTerms.length > 0 ? selectedBus : playerId
        if (!want) return null
        for (const p of players) {
            if (p.bus === want || p.bus.startsWith(want + ".")) return p
        }
        return null
    }
    readonly property string appIcon: selectedInfo && selectedInfo.icon ? selectedInfo.icon : ""
    readonly property string appName: selectedInfo && selectedInfo.identity ? selectedInfo.identity : playerId
    readonly property string overlayIconBase: cfg.iconName !== "" ? cfg.iconName : (appIcon || "audio-x-generic")

    // ───────── overlay state ─────────
    // briefly forces the overlay visible after picking a corner, so you can see where it went
    property bool previewing: false
    Timer { id: previewTimer; interval: 3000; onTriggered: root.previewing = false }
    // control panel inside the overlay (opened by clicking the card)
    property bool overlayPanelOpen: false
    onShouldShowOverlayChanged: if (!shouldShowOverlay) overlayPanelOpen = false
    // also shown while a popup/panel is open, so it doesn't vanish while you use it
    readonly property bool shouldShowOverlay: previewing || expanded || overlayPanelOpen
        || (cfg.overlayEnabled && hasPlayer && (!cfg.onlyWhilePlaying || isPlaying)
            && (!cfg.fullscreenOnly || fullscreenActive))

    // "Only in fullscreen apps": watch whether the focused window is fullscreen
    Loader {
        id: fullscreenLoader
        active: root.cfg.fullscreenOnly
        source: "FullscreenWatcher.qml"
        onStatusChanged: if (fullscreenLoader.status === Loader.Error)
            console.warn("musicoverlay: fullscreen detection unavailable, overlay will always show")
    }
    // if detection can't load, don't hide the overlay forever
    readonly property bool fullscreenActive: fullscreenLoader.status === Loader.Ready
        ? fullscreenLoader.item.fullscreenActive : true

    // ───────── overlay placement ─────────
    readonly property bool isWayland: Qt.platform.pluginName.indexOf("wayland") === 0
    property bool layerShellFailed: false
    readonly property bool useLayerShell: !layerShellFailed
        && (cfg.overlayMethod === 1 || (cfg.overlayMethod === 0 && isWayland))
    readonly property string overlayMethodName: useLayerShell
        ? i18n("Wayland overlay layer (above fullscreen)")
        : (layerShellFailed ? i18n("Plasma OSD window (overlay layer unavailable)") : i18n("Plasma OSD window"))

    // the screen the widget lives on
    readonly property var targetScreen: {
        const ss = Qt.application.screens
        for (let i = 0; i < ss.length; i++) {
            if (ss[i].virtualX === root.Screen.virtualX && ss[i].virtualY === root.Screen.virtualY) return ss[i]
        }
        return ss.length > 0 ? ss[0] : null
    }

    // 0 top-left, 1 top-right, 2 bottom-left, 3 bottom-right
    readonly property bool cornerRight: cfg.corner === 1 || cfg.corner === 3
    readonly property bool cornerBottom: cfg.corner === 2 || cfg.corner === 3
    function setCorner(i) {
        cfg.corner = i
        previewing = true
        previewTimer.restart()
    }

    // Global shortcut (widget settings → Keyboard Shortcuts) toggles the overlay instead of the popup
    // Keyboard shortcut (Settings → Keyboard Shortcuts): show / hide the overlay — nothing else.
    // The system tray also expands the widget on that shortcut; `shortcutRecently` cancels that.
    activationTogglesExpanded: false
    property bool shortcutRecently: false
    Timer { id: shortcutTimer; interval: 400; onTriggered: root.shortcutRecently = false }
    Connections {
        target: Plasmoid
        function onActivated() {
            root.shortcutRecently = true
            shortcutTimer.restart()
            pendingIconAction.stop()          // the tray may already have queued an "icon click"
            root.expanded = false
            root.toggleOverlay()
        }
    }

    function toggleOverlay() {
        overlayPanelOpen = false
        cfg.overlayEnabled = !cfg.overlayEnabled
        if (cfg.overlayEnabled) {             // flash it briefly so you see it came back
            previewing = true
            previewTimer.restart()
        }
    }

    // ───────── instant shortcut via a KDE custom command (bypasses the system tray) ─────────
    // contents/code/toggle.sh writes a word into this pipe; we wait on it and act right away.
    readonly property string listenCmd:
        'f="${XDG_RUNTIME_DIR:-/tmp}/musicoverlay.fifo"; [ -p "$f" ] || { rm -f "$f"; mkfifo -m 600 "$f"; }; head -n 1 < "$f" #listen'
    readonly property string toggleScriptPath: decodeURIComponent(
        Qt.resolvedUrl("../code/toggle.sh").toString().replace(/^file:\/\//, ""))
    function handleCommand(word) {
        switch (word.trim()) {
        case "toggle": toggleOverlay(); break
        case "panel": overlayPanelOpen = !overlayPanelOpen; break
        case "play-pause": case "next": case "previous": control(word.trim()); break
        }
    }
    Timer {                                   // start (or restart) listening
        id: listenTimer
        interval: 50
        running: true
        onTriggered: exec.connectSource(root.listenCmd)
    }

    Plasmoid.icon: "media-playback-start-symbolic"
    // In the system tray: "active" = shown in the tray itself (not hidden under the arrow).
    Plasmoid.status: PlasmaCore.Types.ActiveStatus

    // ───────── widget icon: hidden unless "Show widget icon" is on (the overlay is the widget) ─────────
    // In a panel the icon always shows, otherwise there'd be an empty gap in the panel.
    // Several checks, because inside the system tray the form factor can report as "planar".
    readonly property bool inPanel: Plasmoid.formFactor === PlasmaCore.Types.Horizontal
                                    || Plasmoid.formFactor === PlasmaCore.Types.Vertical
                                    || (Plasmoid.location !== PlasmaCore.Types.Floating
                                        && Plasmoid.location !== PlasmaCore.Types.Desktop)
                                    || inTray
    readonly property bool inTray: {
        try {
            return !!(Plasmoid.containment && Plasmoid.containment.pluginName
                      && Plasmoid.containment.pluginName.indexOf("systemtray") !== -1)
        } catch (e) {
            return false
        }
    }
    readonly property bool widgetHidden: !cfg.showWidgetIcon && !inPanel
    Plasmoid.backgroundHints: widgetHidden ? PlasmaCore.Types.NoBackground : PlasmaCore.Types.DefaultBackground

    // Left-click on the tray icon: 0 = KDE-style popup, 1 = settings window, 2 = control card on screen
    function iconClicked() {
        if (cfg.iconClickAction === 1) openSettings()
        else if (cfg.iconClickAction === 2) overlayPanelOpen = !overlayPanelOpen
        else root.expanded = !root.expanded
    }
    // The system tray may handle the icon click (or the shortcut) itself by expanding the widget.
    // Collapse it, then — after a short wait to make sure it wasn't the shortcut — do the click action.
    // (always "root.expanded": a bare "expanded" in this handler is only a copy of the value)
    onExpandedChanged: {
        if (!root.expanded) return
        if (root.shortcutRecently) {
            Qt.callLater(root.collapse)
            return
        }
        if (root.cfg.iconClickAction !== 0) {
            Qt.callLater(root.collapse)
            pendingIconAction.restart()
        }
    }
    function collapse() {
        root.expanded = false
    }
    Timer {
        id: pendingIconAction
        interval: 120
        onTriggered: {
            if (root.shortcutRecently) return
            if (root.cfg.iconClickAction === 1) root.openSettings()
            else root.overlayPanelOpen = !root.overlayPanelOpen
        }
    }

    function openSettings() {
        Plasmoid.internalAction("configure").trigger()
    }

    // ───────── helpers ─────────
    function sanitize(s) {
        return (s || "").replace(/[^A-Za-z0-9._,%-]/g, "")
    }
    function shellQuote(s) {
        return "'" + String(s || "").replace(/'/g, "'\\''") + "'"
    }
    function fmtTime(us) {
        const s = Math.max(0, Math.floor(us / 1000000))
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0")
    }

    readonly property string sep: "|#|"
    readonly property string playerArg: selectedBus ? "-p " + sanitize(selectedBus) : ""
    readonly property string scriptPath: decodeURIComponent(
        Qt.resolvedUrl("../code/players.sh").toString().replace(/^file:\/\//, ""))
    readonly property string playersCmd: "sh " + shellQuote(scriptPath) + " 2>/dev/null #players"
    readonly property string statusCmd: "playerctl " + playerArg + " metadata --format '"
        + ["{{status}}", "{{playerName}}", "{{artist}}", "{{title}}", "{{album}}",
           "{{mpris:artUrl}}", "{{position}}", "{{mpris:length}}"].join(sep)
        + "' 2>/dev/null #status"

    function control(action) {
        if (selectedBus === null) return
        exec.connectSource("playerctl " + playerArg + " " + action + " 2>/dev/null #" + Date.now())
        refreshSoon.restart()
    }

    function parsePlayers(out) {
        const list = []
        for (const line of (out || "").split("\n")) {
            const f = line.split(sep)
            if (f.length < 4 || f[0] === "") continue
            list.push({ bus: f[0], identity: f[1], desktop: f[2], icon: f[3] })
        }
        players = list

        if (playerTerms.length === 0) { selectedBus = ""; return }
        for (const t of playerTerms) {
            for (const p of list) {
                if (p.bus.toLowerCase().startsWith(t)
                        || p.identity.toLowerCase().includes(t)
                        || p.desktop.toLowerCase().includes(t)) {
                    selectedBus = p.bus
                    return
                }
            }
        }
        selectedBus = null
        parseStatus("")
    }

    function parseStatus(out) {
        const line = (out || "").split("\n")[0]
        const f = line.split(sep)
        if (f.length < 8 || f[0] === "") {
            status = ""; playerId = ""; artist = ""; title = ""; album = ""; artUrl = ""
            position = 0; length = 0
            return
        }
        status = f[0]
        playerId = f[1]
        artist = f[2]
        title = f[3]
        album = f[4]
        artUrl = f[5]
        position = Number(f[6]) || 0
        length = Number(f[7]) || 0
    }

    P5Support.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        onNewData: (sourceName, data) => {
            const out = data["stdout"] || ""
            disconnectSource(sourceName)
            if (sourceName.endsWith("#status")) {
                root.parseStatus(out)
            } else if (sourceName.endsWith("#players")) {
                root.parsePlayers(out)
            } else if (sourceName.endsWith("#listen")) {
                root.handleCommand(out)
                listenTimer.interval = out.trim() === "" ? 1000 : 50   // don't spin if the pipe failed
                listenTimer.restart()
            }
        }
    }

    function pollStatus() {
        if (selectedBus === null) { parseStatus(""); return }   // configured player isn't running
        exec.connectSource(statusCmd)
    }

    Timer {
        id: scan
        interval: 3000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: exec.connectSource(root.playersCmd)
    }
    onPlayerNameChanged: exec.connectSource(playersCmd)
    onSelectedBusChanged: refreshSoon.restart()

    readonly property bool shouldPoll: selectedBus !== null
        && (expanded || overlayPanelOpen || previewing
            || (cfg.overlayEnabled && (!cfg.fullscreenOnly || fullscreenActive)))
    Timer {
        id: poll
        interval: Math.max(250, root.cfg.pollInterval)
        running: root.shouldPoll
        repeat: true
        triggeredOnStart: true
        onRunningChanged: if (running) root.pollStatus()
        onTriggered: root.pollStatus()
    }
    Timer {
        id: refreshSoon
        interval: 200
        onTriggered: root.pollStatus()
    }

    // ───────── overlay A: Wayland layer-shell (default on Wayland) ─────────
    // A small click-through surface pinned to the chosen screen corner by the compositor.
    // Recreated when the corner changes, because layer-shell anchors are set at creation.
    Loader {
        id: layerLoader
        onStatusChanged: {
            if (status === Loader.Error) {
                console.warn("musicoverlay: layer-shell overlay failed to load, falling back to OSD window")
                root.layerShellFailed = true
            }
        }
    }
    function reloadLayer() {
        layerLoader.source = ""
        if (useLayerShell) {
            layerLoader.setSource(Qt.resolvedUrl("OverlayLayer.qml"), { ctl: root })
        }
    }
    onUseLayerShellChanged: reloadLayer()
    readonly property int cornerSetting: cfg.corner
    onCornerSettingChanged: if (useLayerShell) reloadLayer()
    // Overlay takes mouse clicks if "clickable" is on, or while its control card is open
    // (otherwise it's click-through). Fixed at window creation, so recreate on change.
    readonly property bool overlayInput: cfg.overlayClickable || overlayPanelOpen
    // everything that's fixed at window creation; recreate the overlay when any of it changes
    readonly property string layerKey: overlayInput + "|" + (overlayPanelOpen && cfg.closeOnClickAway)
    onLayerKeyChanged: if (useLayerShell) reloadLayer()
    onTargetScreenChanged: if (useLayerShell) reloadLayer()
    Component.onCompleted: reloadLayer()

    // ───────── overlay B: Plasma OSD window (X11, or fallback) ─────────
    PlasmaCore.Dialog {
        id: overlay
        type: PlasmaCore.Dialog.OnScreenDisplay
        location: PlasmaCore.Types.Floating
        flags: Qt.WindowStaysOnTopHint | Qt.WindowDoesNotAcceptFocus | Qt.FramelessWindowHint
        backgroundHints: PlasmaCore.Dialog.NoBackground
        outputOnly: !root.overlayInput
        hideOnWindowDeactivate: false
        visible: root.shouldShowOverlay && !root.useLayerShell

        x: {
            const s = root.targetScreen || root.Screen
            const vx = s ? s.virtualX : 0
            const w = s ? s.width : 0
            return root.cornerRight ? vx + w - dlgCard.width - root.cfg.marginX : vx + root.cfg.marginX
        }
        y: {
            const s = root.targetScreen || root.Screen
            const vy = s ? s.virtualY : 0
            const h = s ? s.height : 0
            return root.cornerBottom ? vy + h - dlgCard.height - root.cfg.marginY : vy + root.cfg.marginY
        }

        mainItem: OverlayCard {
            id: dlgCard
            ctl: root
        }
    }

    // ───────── panel icon ─────────
    preferredRepresentation: compactRepresentation
    compactRepresentation: MouseArea {
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        hoverEnabled: true
        enabled: !root.widgetHidden
        opacity: root.widgetHidden ? 0 : 1
        onClicked: mouse => {
            if (mouse.button === Qt.MiddleButton) {
                root.control("play-pause")
            } else {
                root.iconClicked()
            }
        }
        onWheel: wheel => {
            if (wheel.angleDelta.y > 0) root.control("next")
            else if (wheel.angleDelta.y < 0) root.control("previous")
        }
        Kirigami.Icon {
            anchors.fill: parent
            visible: !root.widgetHidden
            source: "media-playback-start-symbolic"
            fallback: "audio-x-generic-symbolic"
            active: parent.containsMouse
            // dimmed while nothing is playing or the overlay is switched off
            opacity: root.cfg.overlayEnabled && root.isPlaying ? 1 : 0.6
        }
    }

    // ───────── popup when clicking the panel icon ─────────
    fullRepresentation: ColumnLayout {
        Layout.minimumWidth: Kirigami.Units.gridUnit * 18
        Layout.minimumHeight: implicitHeight
        spacing: Kirigami.Units.smallSpacing

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.largeSpacing

            Image {
                visible: root.artUrl !== "" && status !== Image.Error
                source: root.artUrl
                asynchronous: true
                fillMode: Image.PreserveAspectCrop
                sourceSize.width: 128
                sourceSize.height: 128
                Layout.preferredWidth: Kirigami.Units.gridUnit * 4
                Layout.preferredHeight: Kirigami.Units.gridUnit * 4
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                PlasmaComponents3.Label {
                    Layout.fillWidth: true
                    textFormat: Text.PlainText
                    text: root.hasPlayer ? (root.title || i18n("Unknown title"))
                                         : i18n("No player running")
                    font.bold: true
                    elide: Text.ElideRight
                }
                PlasmaComponents3.Label {
                    Layout.fillWidth: true
                    visible: text !== ""
                    textFormat: Text.PlainText
                    text: root.artist
                    opacity: 0.8
                    elide: Text.ElideRight
                }
                RowLayout {
                    Layout.fillWidth: true
                    Kirigami.Icon {
                        visible: root.appIcon !== ""
                        source: root.appIcon
                        Layout.preferredWidth: Kirigami.Units.iconSizes.small
                        Layout.preferredHeight: Kirigami.Units.iconSizes.small
                    }
                    PlasmaComponents3.Label {
                        Layout.fillWidth: true
                        text: root.hasPlayer ? root.appName
                                             : i18n("Watching: %1", root.playerName || i18n("any player"))
                        opacity: 0.55
                        font: Kirigami.Theme.smallFont
                        elide: Text.ElideRight
                    }
                }
            }
        }

        PlasmaComponents3.ProgressBar {
            Layout.fillWidth: true
            visible: root.length > 0
            from: 0
            to: Math.max(1, root.length)
            value: root.position
        }

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            enabled: root.hasPlayer
            PlasmaComponents3.ToolButton {
                icon.name: "media-skip-backward"
                onClicked: root.control("previous")
            }
            PlasmaComponents3.ToolButton {
                icon.name: root.isPlaying ? "media-playback-pause" : "media-playback-start"
                onClicked: root.control("play-pause")
            }
            PlasmaComponents3.ToolButton {
                icon.name: "media-skip-forward"
                onClicked: root.control("next")
            }
        }

        PlasmaComponents3.Switch {
            text: i18n("Show overlay")
            checked: root.cfg.overlayEnabled
            onToggled: root.cfg.overlayEnabled = checked
        }
        PlasmaComponents3.Switch {
            text: i18n("Only in fullscreen apps (games)")
            checked: root.cfg.fullscreenOnly
            onToggled: root.cfg.fullscreenOnly = checked
        }
        PlasmaComponents3.Switch {
            text: i18n("Click the overlay to open these controls")
            checked: root.cfg.overlayClickable
            onToggled: root.cfg.overlayClickable = checked
        }
        PlasmaComponents3.Switch {
            visible: !root.inPanel           // irrelevant in the tray / a panel
            text: i18n("Show widget icon on desktop")
            checked: root.cfg.showWidgetIcon
            onToggled: root.cfg.showWidgetIcon = checked
        }
        PlasmaComponents3.Label { text: i18n("Corner:") }
        GridLayout {
            Layout.fillWidth: true
            columns: 2
            Repeater {
                model: [i18n("Top left"), i18n("Top right"), i18n("Bottom left"), i18n("Bottom right")]
                PlasmaComponents3.Button {
                    Layout.fillWidth: true
                    text: modelData
                    checked: root.cfg.corner === index   // not checkable: keeps the binding
                    onClicked: root.setCorner(index)
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            Item { Layout.fillWidth: true }
            PlasmaComponents3.Button {
                icon.name: "configure"
                text: i18n("Settings…")
                onClicked: root.openSettings()
            }
        }
        PlasmaComponents3.Label {
            Layout.fillWidth: true
            text: i18n("Music overlay v%1 • mode: %2", root.appVersion, root.overlayMethodName)
            opacity: 0.55
            font: Kirigami.Theme.smallFont
            wrapMode: Text.WordWrap
        }
    }
}
