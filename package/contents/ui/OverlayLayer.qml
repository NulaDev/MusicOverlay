import QtQuick
import QtQuick.Window
import org.kde.layershell as LayerShell

// Wayland overlay: a small surface on the layer-shell OVERLAY layer,
// which KWin stacks above fullscreen windows (games). The compositor pins it to the
// chosen screen corner, so it can never end up off-screen.
// The gap from the screen edge is transparent padding inside the surface.
Window {
    id: win

    required property var ctl
    readonly property var cfg: ctl.cfg
    readonly property bool right: ctl.cornerRight
    readonly property bool bottom: ctl.cornerBottom

    screen: ctl.targetScreen
    transientParent: null
    color: "transparent"
    // "Close when clicking away": while the control card is open the overlay takes focus;
    // clicking anywhere else takes focus away, and that closes the card.
    readonly property bool wantFocus: ctl.overlayPanelOpen && cfg.closeOnClickAway
    property bool hadFocus: false
    onActiveChanged: {
        if (win.active) win.hadFocus = true
        else if (win.hadFocus && win.wantFocus) win.ctl.overlayPanelOpen = false
    }
    Shortcut {
        sequence: "Escape"
        enabled: win.wantFocus
        onActivated: win.ctl.overlayPanelOpen = false
    }

    // clickable: click the card for controls. Click-through: mouse goes straight to the game.
    flags: wantFocus ? Qt.FramelessWindowHint
           : ctl.overlayInput
             ? (Qt.FramelessWindowHint | Qt.WindowDoesNotAcceptFocus)
             : (Qt.FramelessWindowHint | Qt.WindowDoesNotAcceptFocus | Qt.WindowTransparentForInput)
    title: "Music overlay"

    width: card.width + cfg.marginX
    height: card.height + cfg.marginY

    LayerShell.Window.scope: "music-overlay"
    LayerShell.Window.layer: LayerShell.Window.LayerOverlay
    LayerShell.Window.anchors: (bottom ? LayerShell.Window.AnchorBottom : LayerShell.Window.AnchorTop)
                               | (right ? LayerShell.Window.AnchorRight : LayerShell.Window.AnchorLeft)
    // 0 = stay clear of panels (doesn't cover your taskbar), but never pushes other windows
    LayerShell.Window.exclusionZone: 0
    LayerShell.Window.keyboardInteractivity: wantFocus ? LayerShell.Window.KeyboardInteractivityOnDemand
                                                       : LayerShell.Window.KeyboardInteractivityNone

    visible: false
    Component.onCompleted: {
        if (wantFocus) {
            // ask for focus as soon as it appears (only on newer layer-shell-qt; ignored if missing)
            try { LayerShell.Window.activateOnShow = true } catch (e) {}
        }
        visible = Qt.binding(() => win.ctl.shouldShowOverlay)
        if (wantFocus) Qt.callLater(win.requestActivate)
    }

    OverlayCard {
        id: card
        ctl: win.ctl
        x: win.right ? 0 : win.cfg.marginX
        y: win.bottom ? 0 : win.cfg.marginY
    }
}
