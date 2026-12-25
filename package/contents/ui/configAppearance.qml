import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import QtQuick.Dialogs
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import org.kde.iconthemes as KIconThemes

KCM.SimpleKCM {
    id: page

    // size & shape
    property alias cfg_overlayWidth: widthSpin.value
    property alias cfg_cornerRadius: radiusSpin.value
    // transparency
    property alias cfg_overlayOpacity: bgOpacitySlider.value
    property alias cfg_contentOpacity: contentOpacitySlider.value
    // colours
    property alias cfg_colorMode: colorModeBox.currentIndex
    property string cfg_bgColor
    property string cfg_textColor
    property string cfg_accentColor
    // font
    property string cfg_fontFamily
    property alias cfg_titleSize: titleSizeSpin.value
    property alias cfg_artistSize: artistSizeSpin.value
    property alias cfg_titleBold: titleBold.checked
    // content
    property alias cfg_showArt: showArt.checked
    property alias cfg_showProgress: showProgress.checked
    property alias cfg_showIcon: showIcon.checked
    property alias cfg_iconName: iconField.text
    property alias cfg_iconMonochrome: iconMono.checked

    // small reusable colour picker: swatch button + dialog
    component ColorPick: RowLayout {
        id: picker
        property string value
        signal picked(string c)
        signal openRequested()
        QQC2.Button {
            implicitWidth: Kirigami.Units.gridUnit * 3
            onClicked: picker.openRequested()
            Rectangle {
                anchors.fill: parent
                anchors.margins: 5
                radius: 3
                color: picker.value
                border.color: Kirigami.Theme.textColor
                border.width: 1
            }
        }
        QQC2.Label { text: picker.value; opacity: 0.7 }
    }

    // ── dialogs: created only when first used, so the page opens instantly ──
    property var colorTarget: null
    function openColorDialog(pickerItem) {
        colorTarget = pickerItem
        colorLoader.active = true
        colorLoader.item.selectedColor = pickerItem.value
        colorLoader.item.open()
    }
    Loader {
        id: colorLoader
        active: false
        sourceComponent: ColorDialog {
            onAccepted: if (page.colorTarget) page.colorTarget.picked(selectedColor.toString())
        }
    }

    function openFontDialog() {
        fontLoader.active = true
        fontLoader.item.selectedFont = Qt.font({
            family: page.cfg_fontFamily !== "" ? page.cfg_fontFamily : Kirigami.Theme.defaultFont.family,
            pointSize: Kirigami.Theme.defaultFont.pointSize
        })
        fontLoader.item.open()
    }
    Loader {
        id: fontLoader
        active: false
        sourceComponent: FontDialog {
            title: i18n("Choose overlay font")
            onAccepted: page.cfg_fontFamily = selectedFont.family
        }
    }

    function openIconDialog() {
        iconLoader.active = true
        iconLoader.item.open()
    }
    Loader {
        id: iconLoader
        active: false
        sourceComponent: KIconThemes.IconDialog {
            id: iconDlg
            onIconNameChanged: if (iconDlg.iconName) iconField.text = iconDlg.iconName
        }
    }

    Kirigami.FormLayout {

        // ── Colours ──
        QQC2.ComboBox {
            id: colorModeBox
            Kirigami.FormData.label: i18n("Background colour:")
            model: [i18n("Dark"), i18n("From album art"), i18n("Custom")]
        }
        ColorPick {
            Kirigami.FormData.label: i18n("Custom background:")
            visible: colorModeBox.currentIndex === 2
            id: pick_bgColor
            value: page.cfg_bgColor
            onPicked: c => page.cfg_bgColor = c
            onOpenRequested: page.openColorDialog(pick_bgColor)
        }
        ColorPick {
            Kirigami.FormData.label: i18n("Text colour:")
            id: pick_textColor
            value: page.cfg_textColor
            onPicked: c => page.cfg_textColor = c
            onOpenRequested: page.openColorDialog(pick_textColor)
        }
        ColorPick {
            Kirigami.FormData.label: i18n("Progress bar colour:")
            id: pick_accentColor
            value: page.cfg_accentColor
            onPicked: c => page.cfg_accentColor = c
            onOpenRequested: page.openColorDialog(pick_accentColor)
        }
        QQC2.Label {
            visible: colorModeBox.currentIndex === 1
            text: i18n("With “From album art”, background and progress bar follow the cover of the current song.")
            opacity: 0.7
            font: Kirigami.Theme.smallFont
            wrapMode: Text.WordWrap
            Layout.preferredWidth: Kirigami.Units.gridUnit * 20
        }

        Item { Kirigami.FormData.isSection: true }

        // ── Transparency ──
        RowLayout {
            Kirigami.FormData.label: i18n("Background opacity:")
            QQC2.Slider {
                id: bgOpacitySlider
                from: 0; to: 100; stepSize: 5
                Layout.preferredWidth: Kirigami.Units.gridUnit * 12
            }
            QQC2.Label { text: Math.round(bgOpacitySlider.value) + "%" }
        }
        RowLayout {
            Kirigami.FormData.label: i18n("Whole overlay opacity:")
            QQC2.Slider {
                id: contentOpacitySlider
                from: 10; to: 100; stepSize: 5
                Layout.preferredWidth: Kirigami.Units.gridUnit * 12
            }
            QQC2.Label { text: Math.round(contentOpacitySlider.value) + "%" }
        }

        Item { Kirigami.FormData.isSection: true }

        // ── Shape ──
        QQC2.SpinBox {
            id: radiusSpin
            Kirigami.FormData.label: i18n("Corner radius (px):")
            from: 0; to: 60
        }
        QQC2.SpinBox {
            id: widthSpin
            Kirigami.FormData.label: i18n("Width (px):")
            from: 180; to: 1000; stepSize: 10
        }

        Item { Kirigami.FormData.isSection: true }

        // ── Font ──
        RowLayout {
            Kirigami.FormData.label: i18n("Font:")
            QQC2.Button {
                icon.name: "preferences-desktop-font"
                text: page.cfg_fontFamily !== "" ? page.cfg_fontFamily : i18n("System default")
                onClicked: page.openFontDialog()
            }
            QQC2.Button {
                icon.name: "edit-reset"
                enabled: page.cfg_fontFamily !== ""
                QQC2.ToolTip.text: i18n("Use the system font")
                QQC2.ToolTip.visible: hovered
                onClicked: page.cfg_fontFamily = ""
            }
        }
        QQC2.SpinBox {
            id: titleSizeSpin
            Kirigami.FormData.label: i18n("Title size (px):")
            from: 8; to: 48
        }
        QQC2.SpinBox {
            id: artistSizeSpin
            Kirigami.FormData.label: i18n("Artist size (px):")
            from: 8; to: 40
        }
        QQC2.CheckBox {
            id: titleBold
            text: i18n("Bold title")
        }
        QQC2.Label {
            Kirigami.FormData.label: i18n("Preview:")
            text: i18n("Song title – Artist")
            font.family: page.cfg_fontFamily !== "" ? page.cfg_fontFamily : Kirigami.Theme.defaultFont.family
            font.pixelSize: titleSizeSpin.value
            font.bold: titleBold.checked
        }

        Item { Kirigami.FormData.isSection: true }

        // ── Content ──
        QQC2.CheckBox {
            id: showArt
            Kirigami.FormData.label: i18n("Show:")
            text: i18n("Album art")
        }
        QQC2.CheckBox {
            id: showProgress
            text: i18n("Progress bar")
        }
        QQC2.CheckBox {
            id: showIcon
            text: i18n("Player icon")
        }
        RowLayout {
            Kirigami.FormData.label: i18n("Icon:")
            enabled: showIcon.checked
            Kirigami.Icon {
                source: iconField.text !== "" ? iconField.text : "audio-x-generic"
                Layout.preferredWidth: Kirigami.Units.iconSizes.medium
                Layout.preferredHeight: Kirigami.Units.iconSizes.medium
            }
            QQC2.TextField {
                id: iconField
                placeholderText: i18n("empty = player's app icon")
                Layout.preferredWidth: Kirigami.Units.gridUnit * 10
            }
            QQC2.Button {
                icon.name: "document-open"
                text: i18n("Browse…")
                onClicked: page.openIconDialog()
            }
            QQC2.Button {
                icon.name: "edit-clear"
                QQC2.ToolTip.text: i18n("Use the player's app icon")
                QQC2.ToolTip.visible: hovered
                onClicked: iconField.text = ""
            }
        }
        QQC2.CheckBox {
            id: iconMono
            enabled: showIcon.checked
            text: i18n("Monochrome / symbolic style (uses text colour)")
        }
        QQC2.Label {
            text: i18n("Tip: Browse… and search “youtube” to pick a YouTube icon from your icon theme.")
            opacity: 0.7
            font: Kirigami.Theme.smallFont
            wrapMode: Text.WordWrap
            Layout.preferredWidth: Kirigami.Units.gridUnit * 20
        }
    }
}
