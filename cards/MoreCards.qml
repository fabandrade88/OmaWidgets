import QtQuick
import "../model/Layout.js" as Layout

// The cards added after the first six, chosen by id. CardLoader hands every id
// it does not draw itself to this, so each new card is a few lines here and a
// sampler on the service, read through `hub`, rather than one more property
// threaded through every surface.
Loader {
  id: root

  property string cardId: ""
  property bool selected: false
  property var settings: null
  property bool arrangeable: false
  property bool inGrid: false
  property string size: "medium"
  property var hub: null

  signal hideRequested(string id)
  signal composingChanged(bool active)

  sourceComponent: {
    if (cardId === Layout.CARD_CALENDAR) return calendarComponent
    if (cardId === Layout.CARD_NOTES) return notesComponent
    if (cardId === Layout.CARD_STORAGE) return storageComponent
    if (cardId === Layout.CARD_CLOCK) return clockComponent
    if (cardId === Layout.CARD_WEATHER) return weatherComponent
    if (cardId === Layout.CARD_PHOTOS) return photosComponent
    if (cardId === Layout.CARD_SHORTCUTS) return shortcutsComponent
    return null
  }

  Component {
    id: calendarComponent
    CalendarCard {
      width: root.width; backgroundOpacity: root.settings.opacity
      selected: root.selected; closable: root.arrangeable
      onCloseRequested: root.hideRequested(root.cardId)
      calendar: root.hub ? root.hub.calendar : null
      config: root.settings
      listRows: !root.inGrid ? 5 : (root.size === "large" ? 12 : 4)
    }
  }

  Component {
    id: notesComponent
    NotesCard {
      width: root.width; backgroundOpacity: root.settings.opacity
      selected: root.selected; closable: root.arrangeable
      onCloseRequested: root.hideRequested(root.cardId)
      notes: root.hub ? root.hub.notes : null
      config: root.settings
      maxLines: !root.inGrid ? 8 : (root.size === "large" ? 15 : 6)
      onComposingChanged: function (active) { root.composingChanged(active) }
    }
  }

  Component {
    id: storageComponent
    StorageCard {
      width: root.width; backgroundOpacity: root.settings.opacity
      selected: root.selected; closable: root.arrangeable
      onCloseRequested: root.hideRequested(root.cardId)
      storage: root.hub ? root.hub.storage : null
      config: root.settings
      maxDisks: root.inGrid && root.size !== "large" ? 2 : 6
    }
  }

  Component {
    id: clockComponent
    ClockCard {
      width: root.width; backgroundOpacity: root.settings.opacity
      selected: root.selected; closable: root.arrangeable
      onCloseRequested: root.hideRequested(root.cardId)
      clock: root.hub ? root.hub.clock : null
      config: root.settings
      // Medium has room for the face and one other place; large for four.
      maxZones: root.inGrid && root.size !== "large" ? 1 : 4
    }
  }

  Component {
    id: weatherComponent
    WeatherCard {
      width: root.width; backgroundOpacity: root.settings.opacity
      selected: root.selected; closable: root.arrangeable
      onCloseRequested: root.hideRequested(root.cardId)
      weather: root.hub ? root.hub.weather : null
      config: root.settings
      maxDays: root.inGrid && root.size !== "large" ? 3 : 7
    }
  }

  Component {
    id: photosComponent
    PhotoCard {
      width: root.width; backgroundOpacity: root.settings.opacity
      selected: root.selected; closable: root.arrangeable
      onCloseRequested: root.hideRequested(root.cardId)
      photos: root.hub ? root.hub.photos : null
      photoRatio: root.inGrid && root.size === "large" ? 0.56 : 0.66
    }
  }

  Component {
    id: shortcutsComponent
    ShortcutsCard {
      width: root.width; backgroundOpacity: root.settings.opacity
      selected: root.selected; closable: root.arrangeable
      onCloseRequested: root.hideRequested(root.cardId)
      shortcuts: root.hub ? root.hub.shortcuts : null
      // Large is one wide row of all of them.
      columns: root.inGrid && root.size === "large" ? 8 : 3
    }
  }
}
