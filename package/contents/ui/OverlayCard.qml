import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami

// The visual "now playing" card. Used by both overlay windows.
Item {
    id: card

    required property var ctl            // the PlasmoidItem (main.qml root)
    readonly property var cfg: ctl.cfg
    readonly property int pad: 10

    // normally the configured width; wider if the open control panel's buttons need it
    width: Math.max(cfg.overlayWidth,
                    ctl.overlayPanelOpen ? controlPanel.implicitWidth + pad * 2 : 0)
    height: Math.max(cardCol.implicitHeight, 1) + pad * 2
    opacity: Math.max(0.1, cfg.contentOpacity / 100)

    // ───────── colours ─────────
    readonly property bool artColorValid: cfg.colorMode === 1 && ctl.artUrl !== "" && artSampler.status === Image.Ready
    readonly property color artBase: imageColors.dominant
    readonly property color baseBg: artColorValid
        ? Qt.rgba(artBase.r * 0.55, artBase.g * 0.55, artBase.b * 0.55, 1)   // darkened so text stays readable
        : (cfg.colorMode === 2 ? cfg.bgColor : "#101014")
    readonly property color bgColor: Qt.rgba(baseBg.r, baseBg.g, baseBg.b, cfg.overlayOpacity / 100)
    readonly property color textColor: cfg.textColor
    readonly property color accentColor: {
        if (!artColorValid) return cfg.accentColor
        const c = imageColors.highlight
        return c.hslLightness < 0.55 ? Qt.lighter(c, 1.6) : c
    }
    readonly property string fontFamily: cfg.fontFamily !== "" ? cfg.fontFamily : Kirigami.Theme.defaultFont.family

    Kirigami.ImageColors {
        id: imageColors
        source: artSampler
    }
    Timer {
        id: recolor
        interval: 150
        onTriggered: imageColors.update()
    }
    readonly property bool winVisible: Window.window ? Window.window.visible : false
    onWinVisibleChanged: if (winVisible) recolor.restart()

    // hidden copy of the art used only for colour extraction
    Item {
        width: 0; height: 0; clip: true
        Image {
            id: artSampler
            width: 64; height: 64
            source: card.cfg.colorMode === 1 ? card.ctl.artUrl : ""
            asynchronous: true
            sourceSize.width: 64
            sourceSize.height: 64
            onStatusChanged: if (artSampler.status === Image.Ready) recolor.restart()
        }
    }

    component Chip: Rectangle {
        id: chip
        property string label: ""
        property string iconName: ""
        property bool on: false
        property color fg: "white"
        property color accent: "#1db954"
        property string fontFamily: ""
        signal activated()
        implicitWidth: Math.max(30, chipRow.implicitWidth + 14)
        implicitHeight: 26
        radius: 6
        color: on ? Qt.rgba(accent.r, accent.g, accent.b, 0.45)
                  : (chipMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.20) : Qt.rgba(1, 1, 1, 0.08))
        Row {
            id: chipRow
            anchors.centerIn: parent
            spacing: 5
            Kirigami.Icon {
                visible: chip.iconName !== ""
                source: chip.iconName
                isMask: true
                color: chip.fg
                width: 16; height: 16
                anchors.verticalCenter: parent.verticalCenter
            }
            Text {
                visible: chip.label !== ""
                text: chip.label
                color: chip.fg
                font.family: chip.fontFamily
                font.pixelSize: 12
                anchors.verticalCenter: parent.verticalCenter
            }
        }
        MouseArea {
            id: chipMouse
            anchors.fill: parent
            hoverEnabled: true
            onClicked: chip.activated()
        }
    }

    // click the card: open/close the control panel · middle-click: play/pause
    // right-click: settings · scroll: next/previous
    MouseArea {
        anchors.fill: parent
        z: -1
        enabled: card.ctl.overlayInput
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) card.ctl.openSettings()
            else if (mouse.button === Qt.MiddleButton) card.ctl.control("play-pause")
            else card.ctl.overlayPanelOpen = !card.ctl.overlayPanelOpen
        }
        onWheel: wheel => {
            if (wheel.angleDelta.y > 0) card.ctl.control("next")
            else if (wheel.angleDelta.y < 0) card.ctl.control("previous")
        }
    }
    // auto-close the panel a few seconds after the mouse leaves
    HoverHandler { id: hover }
    Timer {
        id: closeTimer
        interval: 8000
        running: card.ctl.overlayPanelOpen && !hover.hovered
        onTriggered: card.ctl.overlayPanelOpen = false
    }

    // ───────── look ─────────
    Rectangle {
        anchors.fill: parent
        radius: card.cfg.cornerRadius
        color: card.bgColor
        Behavior on color { ColorAnimation { duration: 500 } }
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.10)
    }

    ColumnLayout {
        id: cardCol
        anchors.fill: parent
        anchors.margins: card.pad
        spacing: 6

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Image {
                visible: card.cfg.showArt && card.ctl.artUrl !== "" && status !== Image.Error
                source: card.ctl.artUrl
                asynchronous: true
                cache: true
                mipmap: true
                fillMode: Image.PreserveAspectCrop
                sourceSize.width: 128
                sourceSize.height: 128
                Layout.preferredWidth: 54
                Layout.preferredHeight: 54
                Layout.alignment: Qt.AlignVCenter
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: 2

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Kirigami.Icon {
                        visible: card.cfg.showIcon
                        // monochrome: try the "-symbolic" variant first, fall back to the normal icon
                        source: card.cfg.iconMonochrome && !card.ctl.overlayIconBase.endsWith("-symbolic")
                                ? card.ctl.overlayIconBase + "-symbolic" : card.ctl.overlayIconBase
                        fallback: card.ctl.overlayIconBase
                        isMask: card.cfg.iconMonochrome
                        color: card.textColor
                        Layout.preferredWidth: card.cfg.titleSize + 2
                        Layout.preferredHeight: card.cfg.titleSize + 2
                    }
                    Text {
                        Layout.fillWidth: true
                        textFormat: Text.PlainText
                        text: card.ctl.hasPlayer
                              ? (card.ctl.isPlaying ? "" : "❚❚  ") + (card.ctl.title || i18n("Unknown title"))
                              : i18n("Music overlay")
                        color: card.textColor
                        font.family: card.fontFamily
                        font.bold: card.cfg.titleBold
                        font.pixelSize: card.cfg.titleSize
                        elide: Text.ElideRight
                        style: Text.Outline
                        styleColor: Qt.rgba(0, 0, 0, 0.35)
                    }
                }
                Text {
                    Layout.fillWidth: true
                    visible: text !== ""
                    textFormat: Text.PlainText
                    text: card.ctl.hasPlayer ? card.ctl.artist : ""
                    color: card.textColor
                    opacity: 0.75
                    font.family: card.fontFamily
                    font.pixelSize: card.cfg.artistSize
                    elide: Text.ElideRight
                }
                RowLayout {
                    Layout.fillWidth: true
                    visible: card.cfg.showProgress && card.ctl.length > 0
                    spacing: 6
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 3
                        radius: 1.5
                        color: Qt.rgba(1, 1, 1, 0.2)
                        Rectangle {
                            height: parent.height
                            radius: parent.radius
                            width: parent.width * Math.min(1, card.ctl.position / Math.max(1, card.ctl.length))
                            color: card.accentColor
                            Behavior on color { ColorAnimation { duration: 500 } }
                        }
                    }
                    Text {
                        text: card.ctl.fmtTime(card.ctl.position) + " / " + card.ctl.fmtTime(card.ctl.length)
                        color: card.textColor
                        opacity: 0.6
                        font.family: card.fontFamily
                        font.pixelSize: Math.max(8, card.cfg.artistSize - 2)
                    }
                }
            }

        }

        // ───────── control panel (click the card) ─────────
        ColumnLayout {
            id: controlPanel
            visible: card.ctl.overlayPanelOpen
            Layout.fillWidth: true
            spacing: 6

            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Qt.rgba(1, 1, 1, 0.12) }

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 6
                Chip {
                    iconName: "media-skip-backward"
                    fg: card.textColor; accent: card.accentColor; fontFamily: card.fontFamily
                    onActivated: card.ctl.control("previous")
                }
                Chip {
                    iconName: card.ctl.isPlaying ? "media-playback-pause" : "media-playback-start"
                    implicitWidth: 44
                    fg: card.textColor; accent: card.accentColor; fontFamily: card.fontFamily
                    onActivated: card.ctl.control("play-pause")
                }
                Chip {
                    iconName: "media-skip-forward"
                    fg: card.textColor; accent: card.accentColor; fontFamily: card.fontFamily
                    onActivated: card.ctl.control("next")
                }
            }

            // corner picker, framed so it's clear the four buttons belong together
            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: cornerBox.implicitWidth + 16
                Layout.preferredHeight: cornerBox.implicitHeight + 14
                radius: 8
                color: Qt.rgba(1, 1, 1, 0.05)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.22)

                ColumnLayout {
                    id: cornerBox
                    anchors.centerIn: parent
                    spacing: 6
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: i18n("Overlay position")
                        color: card.textColor
                        opacity: 0.75
                        font.family: card.fontFamily
                        font.pixelSize: 11
                        font.bold: true
                    }
                    GridLayout {
                        Layout.alignment: Qt.AlignHCenter
                        columns: 2
                        rowSpacing: 6
                        columnSpacing: 6
                        Repeater {
                            model: [i18n("Top left"), i18n("Top right"), i18n("Bottom left"), i18n("Bottom right")]
                            Chip {
                                Layout.fillWidth: true          // both columns same width
                                label: modelData
                                on: card.cfg.corner === index
                                fg: card.textColor; accent: card.accentColor; fontFamily: card.fontFamily
                                onActivated: card.ctl.setCorner(index)
                            }
                        }
                    }
                }
            }

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 6
                Chip {
                    label: i18n("While playing")
                    on: card.cfg.onlyWhilePlaying
                    fg: card.textColor; accent: card.accentColor; fontFamily: card.fontFamily
                    onActivated: card.cfg.onlyWhilePlaying = !card.cfg.onlyWhilePlaying
                }
                Chip {
                    label: i18n("Fullscreen only")
                    iconName: "view-fullscreen"
                    on: card.cfg.fullscreenOnly
                    fg: card.textColor; accent: card.accentColor; fontFamily: card.fontFamily
                    onActivated: card.cfg.fullscreenOnly = !card.cfg.fullscreenOnly
                }
                Chip {
                    label: i18n("Overlay on")
                    iconName: "view-visible"
                    on: card.cfg.overlayEnabled
                    fg: card.textColor; accent: card.accentColor; fontFamily: card.fontFamily
                    onActivated: card.cfg.overlayEnabled = !card.cfg.overlayEnabled
                }
            }
            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 6
                Chip {
                    label: i18n("Click-through")
                    iconName: "object-locked"
                    on: !card.cfg.overlayClickable
                    fg: card.textColor; accent: card.accentColor; fontFamily: card.fontFamily
                    onActivated: card.cfg.overlayClickable = !card.cfg.overlayClickable
                }
                Chip {
                    visible: !card.ctl.inPanel
                    label: i18n("Widget icon")
                    iconName: "view-visible"
                    on: card.cfg.showWidgetIcon
                    fg: card.textColor; accent: card.accentColor; fontFamily: card.fontFamily
                    onActivated: card.cfg.showWidgetIcon = !card.cfg.showWidgetIcon
                }
                Chip {
                    label: i18n("Settings…")
                    iconName: "configure"
                    fg: card.textColor; accent: card.accentColor; fontFamily: card.fontFamily
                    onActivated: {
                        card.ctl.overlayPanelOpen = false
                        card.ctl.openSettings()
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                horizontalAlignment: Text.AlignHCenter
                text: "v" + card.ctl.appVersion + " • " + (card.ctl.appName ? card.ctl.appName + " • " : "") + i18n("click the card to close")
                color: card.textColor
                opacity: 0.5
                font.family: card.fontFamily
                font.pixelSize: 10
                elide: Text.ElideRight
            }
        }
    }
}
