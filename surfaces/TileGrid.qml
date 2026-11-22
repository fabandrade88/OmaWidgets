import QtQuick
import "../tiles"
import "../model/Layout.js" as Layout

// Compact tiles on the desktop: one per card, packed and arrangeable, with the
// Performance tile spanning two columns.
PackedLayout {
  id: root

  required property var system
  required property var gpuService
  required property var pods
  required property var power
  required property var media
  required property var todos
  property var settings: null
  property var hub: null
  property var presence: Layout.defaultState()

  signal profileRequested(string profile)

  readonly property int side: settings.tileSize

  ids: Layout.visibleCards(settings, presence)
  columns: Math.min(settings.columns, Math.max(1, ids.length))
  columnWidth: side
  spacing: settings.spacing
  spanFor: function (id) { return Layout.tileSpan(id) }

  delegate: Component {
    TileLoader {
      width: parent ? parent.width : 0
      tileHeight: root.side
      cardId: parent ? parent.cardId : ""
      selected: parent ? parent.selected : false
      settings: root.settings
      arrangeable: root.arrangeable
      system: root.system; gpuService: root.gpuService; pods: root.pods
      power: root.power; media: root.media; todos: root.todos; hub: root.hub
      onHideRequested: function (id) { root.hideRequested(id) }
    }
  }
}
