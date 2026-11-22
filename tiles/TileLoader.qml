import QtQuick
import "../model/Format.js" as Format
import "../model/Layout.js" as Layout
import "../model/Power.js" as Power

// One compact tile, chosen by id. Shared by compact mode, which packs them, and
// by the tile grid, which draws a card set to "small" as its compact tile.
//
// `tileHeight` is the tile's height; compact mode passes its square side, the
// grid its cells. The width comes from whoever holds the loader.
Loader {
  id: root

  property string cardId: ""
  property bool selected: false
  property var settings: null
  property bool arrangeable: false
  property real tileHeight: 0

  property var system: null
  property var gpuService: null
  property var pods: null
  property var power: null
  property var media: null
  property var todos: null
  // The samplers of the cards added after the first six (WidgetServices): each
  // card reads its own from it, so a new one is not a property threaded here.
  property var hub: null

  signal hideRequested(string id)

  sourceComponent: {
    if (cardId === Layout.CARD_SYSTEM) return systemComponent
    if (cardId === Layout.CARD_PODS) return podsComponent
    if (cardId === Layout.CARD_BATTERY) return batteryComponent
    if (cardId === Layout.CARD_POWER) return powerComponent
    if (cardId === Layout.CARD_MEDIA) return mediaComponent
    if (cardId === Layout.CARD_TODO) return todoComponent
    return cardId !== "" ? moreComponent : null
  }

  Component {
    id: moreComponent
    MoreTiles {
      width: root.width; tileHeight: root.tileHeight; cardId: root.cardId
      settings: root.settings; selected: root.selected; arrangeable: root.arrangeable; hub: root.hub
      onHideRequested: function (id) { root.hideRequested(id) }
    }
  }

  // The chrome every tile shares, set once here rather than on each.
  component Framed: Tile {
    width: root.width
    height: root.tileHeight
    radius: root.settings.tileRadius
    backgroundOpacity: root.settings.opacity
    selected: root.selected
    closable: root.arrangeable
    onCloseRequested: root.hideRequested(root.cardId)
  }

  Component {
    id: systemComponent
    SystemTile {
      width: root.width; height: root.tileHeight
      radius: root.settings.tileRadius; backgroundOpacity: root.settings.opacity
      selected: root.selected; closable: root.arrangeable
      onCloseRequested: root.hideRequested(root.cardId)
      system: root.system; gpuService: root.gpuService; config: root.settings
    }
  }

  Component {
    id: podsComponent
    PodsTile {
      width: root.width; height: root.tileHeight
      radius: root.settings.tileRadius; backgroundOpacity: root.settings.opacity
      selected: root.selected; closable: root.arrangeable
      onCloseRequested: root.hideRequested(root.cardId)
      pods: root.pods; config: root.settings
    }
  }

  Component {
    id: batteryComponent
    Framed {
      glyph: root.power.icon
      label: Layout.tileLabel(Layout.CARD_BATTERY)
      value: root.power.present ? Format.percent(root.power.fraction) : "—"
      caption: Format.duration(root.power.secondsRemaining)
        || (root.power.charging ? "charging" : "")
      fraction: root.power.present ? root.power.fraction : -1
      alert: root.power.low
    }
  }

  Component {
    id: powerComponent
    Framed {
      glyph: Power.profileIcon(root.power.activeProfile)
      label: Layout.tileLabel(Layout.CARD_POWER)
      value: Power.profileLabel(root.power.activeProfile) || "—"
      caption: root.power.onBattery ? "on battery" : "on AC"
      // The ring shows where this profile sits on the saver-to-performance
      // scale, so the tile carries what the segmented control does on the card.
      fraction: {
        var at = root.power.profiles.indexOf(root.power.activeProfile)
        if (at < 0 || root.power.profiles.length < 2) return -1
        return at / (root.power.profiles.length - 1)
      }
      // Arranging comes first: on the desktop a tap selects, and only a tap on
      // the already-selected tile cycles the profile. Nothing is selectable in
      // the overlay, so there it acts on the first tap as before.
      interactive: root.power.profilesAvailable && (!root.arrangeable || root.selected)
      onActivated: root.power.cycleProfile(1)
    }
  }

  Component {
    id: todoComponent
    TodoTile {
      activatable: !root.arrangeable || root.selected
      width: root.width; height: root.tileHeight
      radius: root.settings.tileRadius; backgroundOpacity: root.settings.opacity
      selected: root.selected; closable: root.arrangeable
      onCloseRequested: root.hideRequested(root.cardId)
      todos: root.todos; config: root.settings
    }
  }

  Component {
    id: mediaComponent
    MediaTile {
      activatable: !root.arrangeable || root.selected
      width: root.width; height: root.tileHeight
      radius: root.settings.tileRadius; backgroundOpacity: root.settings.opacity
      selected: root.selected; closable: root.arrangeable
      onCloseRequested: root.hideRequested(root.cardId)
      media: root.media; config: root.settings
    }
  }
}
