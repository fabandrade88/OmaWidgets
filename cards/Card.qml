import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "../ui"
import "../settings"

// Chrome shared by every widget card.
// Colour, radius, border, type scale and spacing all come from the active
// Omarchy theme's own singletons — the same ones the stock panels read — so a
// theme switch restyles these cards in the same frame as the rest of the shell,
// with nothing to configure and no palette of our own to drift out of step.
BorderSurface {
  id: root

  property string title: ""
  property string glyph: ""
  property string meta: ""
  property bool compact: false
  property bool alert: false
  property bool selected: false
  property bool closable: false
  property bool hovered: false

  signal closeRequested()
  property real backgroundOpacity: 0.92

  // A card with options turns round to show them, from its gear or a
  // right-click: `optionsId` names whose options (empty, no gear), and the
  // card asks for each change with `optionRequested` rather than writing it.
  property string optionsId: ""
  property var optionsConfig: ({})
  property bool configuring: false
  // In the grid a card is a fixed height, and long options scroll within it.
  property real heightLimit: -1
  signal optionRequested(string key, var value)

  function toggleOptions() {
    if (configuring) options.commit()
    configuring = optionsId !== "" && !configuring
  }

  readonly property color foreground: Commons.Color.popups.text
  readonly property color dim: Qt.darker(foreground, 1.45)
  readonly property color accent: alert ? Commons.Color.urgent : Commons.Color.accent
  readonly property string fontFamily: Style.font.family

  default property alias content: contentColumn.children

  color: Util.alpha(Commons.Color.popups.background, backgroundOpacity)
  radius: Style.cornerRadius
  // Selection is drawn as a flat accent border rather than the theme's own
  // selected-control tokens: some themes give those zero width, and a selection
  // you cannot see is worse than one that does not match the palette exactly.
  borderSpec: selected
    ? Border.flat(Commons.Color.accent, Math.max(2, Style.space(2)))
    : Border.surfaceSpec("popups", "border", Commons.Color.popups.border, Math.max(1, Style.space(1)))
  padding: compact ? Style.spacing.popupPadding : Style.spacing.panelPadding

  readonly property real chrome: contentTopInset + header.implicitHeight + gap + contentBottomInset
  implicitHeight: chrome + (configuring ? optionsView.height : contentColumn.implicitHeight)

  readonly property real gap: configuring || contentColumn.children.length > 0
    ? (compact ? Style.spacing.md : Style.spacing.lg) : 0

  Row {
    id: header
    anchors.top: parent.top
    anchors.topMargin: root.contentTopInset
    anchors.left: parent.left
    anchors.leftMargin: root.contentLeftInset
    anchors.right: parent.right
    anchors.rightMargin: root.contentRightInset
    spacing: Style.spacing.md

    Text {
      id: glyphText
      textFormat: Text.PlainText
      visible: root.glyph !== ""
      text: root.glyph
      color: root.accent
      font.family: root.fontFamily
      font.pixelSize: Style.font.icon
      anchors.verticalCenter: titleColumn.verticalCenter
    }

    Column {
      id: titleColumn
      width: parent.width - (glyphText.visible ? glyphText.width + parent.spacing : 0)
      spacing: Style.space(1)

      Text {
        textFormat: Text.PlainText
        width: parent.width
        // Device and model names arrive over Bluetooth and CPU strings come from
        // /proc, so every title is foreign text: PlainText and elided, never
        // interpreted and never allowed to stretch the card.
        text: root.title
        color: root.foreground
        font.family: root.fontFamily
        font.pixelSize: Style.font.subtitle
        font.bold: true
        elide: Text.ElideRight
      }

      Text {
        textFormat: Text.PlainText
        width: parent.width
        visible: root.meta !== ""
        text: (root.configuring ? "options" : root.meta).toUpperCase()
        color: root.dim
        font.family: root.fontFamily
        font.pixelSize: Style.font.caption
        font.bold: true
        font.letterSpacing: 1.1
        elide: Text.ElideRight
      }
    }
  }

  // Hover is tracked with a handler rather than a MouseArea so it never takes
  // the press away from anything inside the widget.
  HoverHandler {
    id: hover
    enabled: root.closable || root.optionsId !== ""
    onHoveredChanged: root.hovered = hovered
  }

  CloseButton {
    id: closeButton
    // Inside the card's padding, level with its title, rather than in the
    // corner where the rounding crowds them.
    anchors.top: parent.top
    anchors.topMargin: root.contentTopInset
    anchors.right: parent.right
    anchors.rightMargin: root.contentRightInset
    z: 20
    shown: root.closable && root.hovered
    onActivated: root.closeRequested()
  }

  OptionsButton {
    anchors.top: parent.top
    anchors.topMargin: root.contentTopInset
    anchors.right: closeButton.visible ? closeButton.left : parent.right
    anchors.rightMargin: closeButton.visible ? Style.spacing.sm : root.contentRightInset
    z: 20
    visible: root.optionsId !== "" && (opacity > 0)
    shown: root.optionsId !== "" && root.hovered
    open: root.configuring
    onActivated: root.toggleOptions()
  }

  // Right-click is the other way round, except while arranging, when it
  // resizes the tile instead.
  TapHandler {
    enabled: root.optionsId !== "" && !root.closable
    acceptedButtons: Qt.RightButton
    onTapped: root.toggleOptions()
  }

  Flickable {
    id: optionsView
    visible: root.configuring
    anchors.top: header.bottom
    anchors.topMargin: root.gap
    anchors.left: parent.left
    anchors.leftMargin: root.contentLeftInset
    anchors.right: parent.right
    anchors.rightMargin: root.contentRightInset
    height: root.heightLimit > 0 ? Math.max(0, Math.min(options.implicitHeight, root.heightLimit - root.chrome))
      : options.implicitHeight
    contentWidth: width
    contentHeight: options.implicitHeight
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    CardOptions {
      id: options
      width: optionsView.width
      active: root.configuring
      cardId: root.optionsId
      config: root.optionsConfig
      onOptionChanged: function (key, value) { root.optionRequested(key, value) }
      onDismissed: root.toggleOptions()
    }
  }

  Column {
    id: contentColumn
    visible: !root.configuring
    anchors.top: header.bottom
    anchors.topMargin: root.gap
    anchors.left: parent.left
    anchors.leftMargin: root.contentLeftInset
    anchors.right: parent.right
    anchors.rightMargin: root.contentRightInset
    spacing: root.compact ? Style.spacing.sm : Style.spacing.md
  }
}
