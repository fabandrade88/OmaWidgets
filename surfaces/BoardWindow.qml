import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Ui
import "../model/Layout.js" as Layout

// The tile grid on one screen's desktop.
//
// It covers the whole usable area, because a tile may sit in any cell, but it
// only takes input where a tile is: the mask below is the tiles themselves, so
// a double-click on the empty wallpaper still reaches Omarchy's background and
// theme pickers. While a tile is being dragged the mask lifts, so the drag
// keeps the pointer wherever it goes.
//
// Everything else is the desktop surface's own decisions, repeated: the bottom
// layer, the keyboard only while something is typed into, and the bar's space
// respected rather than reserved.
PanelWindow {
  id: surface

  required property var modelData
  required property var system
  required property var gpuService
  required property var pods
  required property var power
  required property var media
  required property var todos
  property var config: ({})
  property var hub: null
  property bool showCards: true
  property string selectedId: ""
  property bool composing: false

  signal selectRequested(string id)
  signal tilesRequested(var tiles, var sizes)
  signal hideRequested(string id)
  signal profileRequested(string profile)
  signal composingRequested(bool active)

  readonly property alias board: tileBoard

  screen: modelData
  visible: showCards && !remapGuard.remapping && tileBoard.ids.length > 0
  color: "transparent"

  WlrLayershell.namespace: "omawidgets-desktop"
  WlrLayershell.layer: WlrLayer.Bottom
  WlrLayershell.keyboardFocus: composing ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
  exclusionMode: ExclusionMode.Normal
  exclusiveZone: 0

  anchors { top: true; bottom: true; left: true; right: true }

  mask: tileBoard.draggingId !== "" ? null : tilesRegion

  // One region per card that exists, each following its tile. A card that is
  // not on the board has no item, and so no region.
  Region {
    id: tilesRegion
    Region { item: tileBoard.slotItems[Layout.CARD_SYSTEM] || null }
    Region { item: tileBoard.slotItems[Layout.CARD_MEDIA] || null }
    Region { item: tileBoard.slotItems[Layout.CARD_TODO] || null }
    Region { item: tileBoard.slotItems[Layout.CARD_PODS] || null }
    Region { item: tileBoard.slotItems[Layout.CARD_BATTERY] || null }
    Region { item: tileBoard.slotItems[Layout.CARD_POWER] || null }
    Region { item: tileBoard.slotItems[Layout.CARD_CALENDAR] || null }
    Region { item: tileBoard.slotItems[Layout.CARD_NOTES] || null }
    Region { item: tileBoard.slotItems[Layout.CARD_STORAGE] || null }
    Region { item: tileBoard.slotItems[Layout.CARD_CLOCK] || null }
    Region { item: tileBoard.slotItems[Layout.CARD_WEATHER] || null }
    Region { item: tileBoard.slotItems[Layout.CARD_PHOTOS] || null }
    Region { item: tileBoard.slotItems[Layout.CARD_SHORTCUTS] || null }
  }

  ScreenMoveRemap {
    id: remapGuard
    window: surface
  }

  TileBoard {
    id: tileBoard
    anchors.fill: parent
    anchors.leftMargin: surface.config.marginX
    anchors.rightMargin: surface.config.marginX
    anchors.topMargin: surface.config.marginY
    anchors.bottomMargin: surface.config.marginY
    system: surface.system
    gpuService: surface.gpuService
    pods: surface.pods
    power: surface.power
    media: surface.media
    todos: surface.todos
    hub: surface.hub
    settings: surface.config
    presence: ({
      hasPods: !!(surface.pods && surface.pods.hasBattery),
      hasMedia: !!(surface.media && surface.media.hasMedia)
    })
    arrangeable: true
    selectedId: surface.selectedId
    onSelectRequested: function (id) { surface.selectRequested(id) }
    onTilesRequested: function (tiles, sizes) { surface.tilesRequested(tiles, sizes) }
    onHideRequested: function (id) { surface.hideRequested(id) }
    onProfileRequested: function (profile) { surface.profileRequested(profile) }
    onComposingChanged: function (active) { surface.composingRequested(active) }
  }
}
