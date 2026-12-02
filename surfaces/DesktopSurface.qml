import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Ui
import "../model/Layout.js" as Layout
import "../model/Settings.js" as Settings

// The cards on the wallpaper, the way macOS puts widgets on the desktop.
//
// Two decisions make it behave like a desktop widget rather than an overlay:
//
//   * WlrLayer.Bottom sits above the wallpaper and below every application
//     window, so the cards are there when you look at the desktop and gone when
//     you are working.
//   * The window is sized to the cards, not to the screen, and anchored to one
//     corner. A full-screen surface would swallow the double-click Omarchy uses
//     on empty wallpaper to open the background and theme pickers.
//
// The tile grid is the exception: tiles may sit anywhere, so its window covers
// the screen and masks its input to the tiles instead — see BoardWindow.
Item {
  id: root

  required property var system
  required property var gpuService
  required property var pods
  required property var power
  required property var media
  required property var todos
  property var config: Settings.DEFAULTS
  property bool showCards: true
  property var hub: null
  property string selectedId: ""

  signal profileRequested(string profile)
  signal selectRequested(string id)
  signal orderRequested(var ids)
  signal hideRequested(string id)
  signal tilesRequested(var tiles, var sizes)

  // The desktop layer refuses the keyboard by default — that is what stops a
  // desktop widget stealing keys from the window you are working in. It asks for
  // it only while something on it is being typed into, and gives it straight
  // back. OnDemand rather than Exclusive, so the compositor hands focus over on
  // a click rather than seizing it. Counted, not a flag: a note being edited
  // and a card showing its options are two askers, and one letting go must not
  // take the keyboard from the other.
  property int composers: 0
  readonly property bool composing: composers > 0
  function compose(active) { composers = Math.max(0, composers + (active ? 1 : -1)) }
  // Hidden cards are typed into by nobody.
  onShowCardsChanged: if (!showCards) composers = 0
  // OnDemand only hands the keyboard over on the next click, and the click
  // that asked for it has already happened, so the first keys went nowhere.
  // The layer holds it exclusively for a moment to take it, then goes back to
  // OnDemand, which keeps it until a click lands elsewhere.
  property bool grabbing: false
  onComposingChanged: {
    grabbing = composing
    if (composing) grabEnd.restart()
  }
  Timer { id: grabEnd; interval: 250; onTriggered: root.grabbing = false }
  readonly property int keyboardMode: !composing ? WlrKeyboardFocus.None
    : grabbing ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand

  readonly property var placement: Layout.anchorsFor(config.position)
  readonly property bool grid: Layout.usesGrid(config)

  // The first screen's board, in cells, so a keybind can move a tile without a
  // pointer to say which screen it means.
  readonly property var gridBounds: boards.instances.length > 0 && boards.instances[0]
    ? { cols: boards.instances[0].board.cols, rows: boards.instances[0].board.rows }
    : { cols: 0, rows: 0 }

  // An empty `monitor` setting means every screen. A name that matches nothing
  // yields no surface, which is the honest outcome of asking for a screen that
  // is not attached.
  readonly property var targetScreens: {
    var wanted = String(config.monitor || "")
    var all = Quickshell.screens
    if (wanted === "") return all
    var out = []
    for (var i = 0; i < all.length; i++) if (all[i] && all[i].name === wanted) out.push(all[i])
    return out
  }

  Variants {
    model: root.grid ? [] : root.targetScreens

    PanelWindow {
      id: surface
      required property var modelData

      screen: modelData
      visible: root.showCards && !remapGuard.remapping && stack.visibleCards.length > 0
      color: "transparent"

      WlrLayershell.namespace: "omawidgets-desktop"
      // Above the wallpaper, below application windows.
      WlrLayershell.layer: WlrLayer.Bottom
      // The cards are clickable but never take the keyboard: a desktop widget
      // that stole focus from the focused window would be a bug, not a feature.
      WlrLayershell.keyboardFocus: root.keyboardMode
      // Reserve no space of our own, but respect everyone else's.
      //
      // ExclusionMode.Ignore sets a layer-shell exclusive zone of -1, which asks
      // the compositor to ignore every other surface's zone — so a top-anchored
      // card landed underneath the bar. Normal with a zero zone is the pair that
      // means "reserve nothing, but stay clear of the bar", and it works the
      // same whichever edge the user has put the bar on.
      exclusionMode: ExclusionMode.Normal
      exclusiveZone: 0

      anchors {
        top: root.placement.top
        bottom: root.placement.bottom
        left: root.placement.left
        right: root.placement.right
      }

      margins {
        top: root.config.marginY
        bottom: root.config.marginY
        left: root.config.marginX
        right: root.config.marginX
      }

      implicitWidth: stack.implicitWidth
      implicitHeight: stack.implicitHeight

      ScreenMoveRemap {
        id: remapGuard
        window: surface
      }

      CardStack {
        id: stack
        anchors.centerIn: parent
        system: root.system
        gpuService: root.gpuService
        pods: root.pods
        power: root.power
        media: root.media
        todos: root.todos
        hub: root.hub
        config: root.config
        arrangeable: true
        selectedId: root.selectedId
        onProfileRequested: function (profile) { root.profileRequested(profile) }
        onSelectRequested: function (id) { root.selectRequested(id) }
        onOrderRequested: function (ids) { root.orderRequested(ids) }
        onHideRequested: function (id) { root.hideRequested(id) }
        onComposingChanged: function (active) { root.compose(active) }
      }
    }
  }

  Variants {
    id: boards
    model: root.grid ? root.targetScreens : []

    BoardWindow {
      system: root.system
      gpuService: root.gpuService
      pods: root.pods
      power: root.power
      media: root.media
      todos: root.todos
      hub: root.hub
      config: root.config
      showCards: root.showCards
      selectedId: root.selectedId
      keyboardMode: root.keyboardMode
      onSelectRequested: function (id) { root.selectRequested(id) }
      onTilesRequested: function (tiles, sizes) { root.tilesRequested(tiles, sizes) }
      onHideRequested: function (id) { root.hideRequested(id) }
      onProfileRequested: function (profile) { root.profileRequested(profile) }
      onComposingRequested: function (active) { root.compose(active) }
    }
  }
}
