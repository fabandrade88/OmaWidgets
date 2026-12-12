import QtQuick
import Quickshell.Io
import qs.Commons
import qs.Ui
import "settings"
import "model/Arrange.js" as Arrange
import "model/Layout.js" as Layout
import "model/Update.js" as Update
import "model/Settings.js" as Settings
import "model/CardOptions.js" as CardOptions

// Bar widget entry point: the icon in the bar, and the popup that configures the
// cards.
//
// It is also the plugin's only write path to shell.json. The service reads the
// same entry but never edits it, so a setting can only change in one place.
Panel {
  id: root

  ipcTarget: "omawidgets-bar"
  manageIpc: false

  property int cursorIndex: -1

  // The host injects `bar` as a capability-scoped facade whose `shell` can look
  // up this plugin's own service and nothing else. Under a replacement bar that
  // facade is service-less by design, so every read here tolerates a null.
  readonly property var service: bar && bar.shell && typeof bar.shell.serviceFor === "function"
    ? bar.shell.serviceFor(moduleName) : null
  readonly property bool serviceAvailable: service !== null
  readonly property var config: Settings.normalize(settings)
  readonly property var power: service ? service.power : null

  readonly property bool desktopShown: config.desktop
  readonly property color iconColor: desktopShown ? barForeground : Qt.darker(barForeground, 1.55)

  // updateEntryInline replaces the whole entry, so a write sends all of it.
  // Copy what the host injected, merge, then normalise: normalising first
  // would persist anything the normaliser misreads as a default — which is
  // how changing the position once discarded the card order.
  function write(changes) {
    if (!bar || !bar.shell || typeof bar.shell.updateEntryInline !== "function") return
    var merged = ({})
    for (var key in settings) merged[key] = settings[key]
    for (var change in changes) merged[change] = changes[change]
    var next = Settings.normalize(merged)
    settings = next
    bar.shell.updateEntryInline(moduleName, next)
  }

  // One setting, by name: the panel sends numbers, strings and flags the same
  // way, and this is the only place that turns one into a write.
  function writeOne(key, value) {
    var change = ({})
    change[key] = value
    write(change)
  }

  // Updating is Omarchy's job, in a terminal, with a diff the user reads first.
  // This opens that terminal and types the command; it never touches the
  // checkout itself, and the id is re-validated on the way out so nothing but a
  // plugin id can reach the command line.
  function runUpdate() {
    var id = Update.commandId(moduleName)
    if (id === "") return
    updateProcess.command = ["omarchy-launch-floating-terminal-with-presentation",
      "omarchy plugin update " + id]
    updateProcess.running = true
    close()
  }

  function toggleDesktop() {
    write({ desktop: !config.desktop })
  }

  function setPosition(position) {
    if (Layout.POSITIONS.indexOf(String(position)) === -1) return false
    write({ position: position })
    return true
  }

  function setProfile(profile) {
    if (service) service.setProfile(profile)
  }

  function openOverlay() {
    close()
    if (service) service.toggleOverlay()
  }

  // Sampling is gated on someone looking at a surface, so the popup says when it
  // is open. Both edges matter: a popup left open would otherwise poll forever.
  onOpenedChanged: if (service) service.panelViewing = opened
  Component.onDestruction: if (service) service.panelViewing = false

  // The host re-injects `settings` as soon as they change on disk; the
  // service's snapshot lags a beat, so they are pushed there, or the desktop
  // cards would act on the previous write.
  function pushSettings() {
    if (service) service.applySettings(settings)
  }

  onSettingsChanged: pushSettings()
  onServiceChanged: pushSettings()
  Component.onCompleted: pushSettings()

  // Selecting, hiding and dragging happen on the desktop; persisting, here.
  Connections {
    target: root.service ? root.service.arranger : null
    ignoreUnknownSignals: true
    function onCardsChangeRequested(cards) { root.write({ cards: cards }) }
    // A resize changes both maps in one write, so neither lands without the other.
    function onTilesChangeRequested(tiles, sizes) { root.write(sizes ? { tiles: tiles, sizes: sizes } : { tiles: tiles }) }
  }
  // A card's own options, from its back: only those keys, nothing else.
  Connections {
    target: root.service ? root.service.widgets : null
    function onOptionRequested(key, value) { if (CardOptions.allowed(key)) root.writeOne(key, value) }
  }

  implicitWidth: root.vertical ? root.barSize : button.implicitWidth // a side bar: as wide as the bar
  implicitHeight: button.implicitHeight

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "󰜫"
    foreground: root.iconColor
    tooltipText: root.desktopShown ? "OmaWidgets · cards shown" : "OmaWidgets · cards hidden"
    onPressed: function (pressedButton) {
      if (pressedButton === Qt.RightButton) root.toggleDesktop()
      else if (pressedButton === Qt.MiddleButton) root.openOverlay()
      else root.toggle()
    }
  }

  Process { id: updateProcess }

  BarIpc {
    widget: root
    ipcTarget: root.ipcTarget
  }

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: keyCatcher
    popoutSwitching: root.popoutSwitching
    popoutSwitchClosing: root.popoutSwitchClosing
    contentWidth: panel.fittedContentWidth(Style.space(320))
    contentHeight: panel.fittedContentHeight(content.implicitHeight)

    PanelKeyCatcher {
      id: keyCatcher
      anchors.fill: parent
      onCloseRequested: root.close()
      onTabRequested: function (direction) { root.switchPanel(direction) }
      // Left and right walk the power profiles, which is the one control here
      // worth reaching without the mouse.
      onMoveRequested: function (dx, dy) {
        if (dx !== 0 && root.service) root.service.power.stepProfile(dx)
      }

      Flickable {
        anchors.fill: parent
        contentWidth: width
        contentHeight: content.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        SettingsPanel {
          id: content
          width: parent.width
          config: root.config
          power: root.power
          updates: root.service ? root.service.updates : null
          serviceAvailable: root.serviceAvailable
          onDesktopToggled: root.toggleDesktop()
          onCompactToggled: root.write({ compact: !root.config.compact })
          onCoreBarsToggled: root.write({ showCoreBars: !root.config.showCoreBars })
          onCardToggled: function (card) {
            root.write({ cards: Arrange.toggleCard(root.config.cards, card, Settings.KNOWN_CARDS) })
          }
          onPositionPicked: function (position) { root.setPosition(position) }
          onOverlayRequested: root.openOverlay()
          onProfileRequested: function (profile) { root.setProfile(profile) }
          onSettingChanged: function (key, value) { root.writeOne(key, value) }
          onTextSettingChanged: function (key, value) { root.writeOne(key, value) }
          onFlagToggled: function (key) { root.writeOne(key, !root.config[key]) }
          onUpdateCheckRequested: if (root.service) root.service.updates.check(true)
          onUpdateRequested: root.runUpdate()
        }
      }
    }
  }
}
