import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import org.kde.plasma.plasma5support as P5Support

KCM.SimpleKCM {
    id: page

    property alias cfg_playerName: playerField.text
    property alias cfg_overlayEnabled: overlayEnabled.checked
    property alias cfg_overlayClickable: overlayClickable.checked
    property alias cfg_iconClickAction: iconClickBox.currentIndex
    property alias cfg_closeOnClickAway: closeOnClickAway.checked
    property alias cfg_showWidgetIcon: showWidgetIcon.checked
    property alias cfg_onlyWhilePlaying: onlyWhilePlaying.checked
    property alias cfg_fullscreenOnly: fullscreenOnly.checked
    property alias cfg_pollInterval: pollSpin.value
    property alias cfg_overlayMethod: methodBox.currentIndex
    property alias cfg_corner: cornerBox.currentIndex
    property alias cfg_marginX: marginXSpin.value
    property alias cfg_marginY: marginYSpin.value

    property var detectedPlayers: []

    P5Support.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        onNewData: (sourceName, data) => {
            disconnectSource(sourceName)
            const list = []
            for (const line of (data["stdout"] || "").split("\n")) {
                const f = line.split("|#|")
                if (f.length < 4 || f[0] === "") continue
                // what to put in the field: app name if known, else bus name without ".instanceNNN"
                const term = f[1] !== "" ? f[1] : f[0].split(".")[0]
                list.push({ label: f[1] !== "" ? f[1] : f[0], term: term, bus: f[0], icon: f[3] })
            }
            page.detectedPlayers = list
        }
    }
    function shellQuote(s) {
        return "'" + String(s || "").replace(/'/g, "'\\''") + "'"
    }
    function detect() {
        const path = decodeURIComponent(
            Qt.resolvedUrl("../code/players.sh").toString().replace(/^file:\/\//, ""))
        exec.connectSource("sh " + shellQuote(path) + " 2>/dev/null #" + Date.now())
    }
    Component.onCompleted: detect()

    Kirigami.FormLayout {
        QQC2.TextField {
            id: playerField
            Kirigami.FormData.label: i18n("Player:")
            placeholderText: i18n("empty = any player")
            Layout.preferredWidth: Kirigami.Units.gridUnit * 14
        }
        QQC2.Label {
            text: i18n("Matches app name or player id. Comma-separated = priority order, e.g. youtube,spotify")
            opacity: 0.7
            font: Kirigami.Theme.smallFont
            wrapMode: Text.WordWrap
            Layout.preferredWidth: Kirigami.Units.gridUnit * 22
        }
        Flow {
            Kirigami.FormData.label: i18n("Running now:")
            Layout.preferredWidth: Kirigami.Units.gridUnit * 22
            spacing: Kirigami.Units.smallSpacing
            Repeater {
                model: page.detectedPlayers
                QQC2.Button {
                    text: modelData.label
                    icon.name: modelData.icon
                    QQC2.ToolTip.text: modelData.bus
                    QQC2.ToolTip.visible: hovered
                    onClicked: playerField.text = modelData.term
                }
            }
            QQC2.Label {
                visible: page.detectedPlayers.length === 0
                text: i18n("none found (is playerctl installed?)")
                opacity: 0.7
            }
            QQC2.Button {
                icon.name: "view-refresh"
                text: i18n("Detect")
                onClicked: page.detect()
            }
        }

        Item { Kirigami.FormData.isSection: true }

        QQC2.CheckBox {
            id: overlayEnabled
            Kirigami.FormData.label: i18n("Overlay:")
            text: i18n("Show overlay")
        }
        QQC2.CheckBox {
            id: onlyWhilePlaying
            text: i18n("Only while music is playing")
        }
        QQC2.CheckBox {
            id: fullscreenOnly
            text: i18n("Only while a fullscreen app (e.g. a game) is focused")
        }
        QQC2.ComboBox {
            id: iconClickBox
            Kirigami.FormData.label: i18n("Clicking the tray icon:")
            model: [i18n("Shows the player popup"), i18n("Opens these settings"),
                    i18n("Opens the control card on screen")]
        }
        QQC2.CheckBox {
            id: closeOnClickAway
            text: i18n("Close the control card when clicking away (or pressing Esc)")
        }
        QQC2.Label {
            text: i18n("Middle-click the icon = play/pause, scroll on it = next/previous.")
            wrapMode: Text.WordWrap
            Layout.preferredWidth: Kirigami.Units.gridUnit * 22
            opacity: 0.7
            font: Kirigami.Theme.smallFont
        }

        QQC2.CheckBox {
            id: overlayClickable
            text: i18n("Click the overlay to open its controls")
        }
        QQC2.Label {
            text: i18n("Turn off for full click-through, so the game gets every click even on the overlay.")
            opacity: 0.7
            font: Kirigami.Theme.smallFont
            wrapMode: Text.WordWrap
            Layout.preferredWidth: Kirigami.Units.gridUnit * 22
        }

        QQC2.CheckBox {
            id: showWidgetIcon
            Kirigami.FormData.label: i18n("Widget icon:")
            text: i18n("Show widget icon on desktop")
        }

        QQC2.ComboBox {
            id: methodBox
            Kirigami.FormData.label: i18n("Overlay mode:")
            model: [i18n("Automatic (recommended)"),
                    i18n("Wayland overlay layer – above fullscreen games"),
                    i18n("Plasma OSD window (X11 / fallback)")]
        }

        Item { Kirigami.FormData.isSection: true }

        QQC2.ComboBox {
            id: cornerBox
            Kirigami.FormData.label: i18n("Position:")
            model: [i18n("Top left"), i18n("Top right"), i18n("Bottom left"), i18n("Bottom right")]
        }
        QQC2.SpinBox {
            id: marginXSpin
            Kirigami.FormData.label: i18n("Gap from side (px):")
            from: 0; to: 2000
        }
        QQC2.SpinBox {
            id: marginYSpin
            Kirigami.FormData.label: i18n("Gap from top/bottom (px):")
            from: 0; to: 2000
        }
        QQC2.Label {
            text: i18n("Tip: you can also switch corners from the arrow buttons in the widget's popup.")
            opacity: 0.7
            font: Kirigami.Theme.smallFont
            wrapMode: Text.WordWrap
            Layout.preferredWidth: Kirigami.Units.gridUnit * 22
        }

        Item { Kirigami.FormData.isSection: true }

        QQC2.TextField {
            id: cmdField
            Kirigami.FormData.label: i18n("Shortcut command:")
            readOnly: true
            selectByMouse: true
            Layout.preferredWidth: Kirigami.Units.gridUnit * 22
            text: "sh " + decodeURIComponent(Qt.resolvedUrl("../code/toggle.sh").toString().replace(/^file:\/\//, ""))
        }
        QQC2.Button {
            icon.name: "edit-copy"
            text: i18n("Select command to copy")
            onClicked: { cmdField.forceActiveFocus(); cmdField.selectAll() }
        }
        QQC2.Label {
            text: i18n("Best way to show/hide the overlay with a key (instant, works in games): System Settings → Keyboard → Shortcuts → Add New → Command or Script → paste this command → set your key. Add “ panel”, “ play-pause”, “ next” or “ previous” at the end for other actions. Then clear the key in this widget's “Keyboard Shortcuts” tab so they don't clash.")
            opacity: 0.7
            font: Kirigami.Theme.smallFont
            wrapMode: Text.WordWrap
            Layout.preferredWidth: Kirigami.Units.gridUnit * 22
        }

        Item { Kirigami.FormData.isSection: true }

        QQC2.SpinBox {
            id: pollSpin
            Kirigami.FormData.label: i18n("Refresh every (ms):")
            from: 250; to: 10000; stepSize: 250
        }
    }
}
