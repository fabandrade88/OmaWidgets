import QtQuick
import "../model/Calendar.js" as Calendar
import "../model/Layout.js" as Layout
import "../model/Notes.js" as Notes
import "../model/Storage.js" as Storage
import "../model/WorldClock.js" as WorldClock
import "../model/Weather.js" as Weather
import "../model/Shortcuts.js" as Shortcuts

// The compact tiles of the cards added after the first six, chosen by id:
// TileLoader hands on every id it does not draw itself, the same way CardLoader
// hands on to MoreCards.
Loader {
  id: root

  property string cardId: ""
  property bool selected: false
  property var settings: null
  property bool arrangeable: false
  property real tileHeight: 0
  property var hub: null

  signal hideRequested(string id)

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

  component Framed: Tile {
    width: root.width
    height: root.tileHeight
    radius: root.settings.tileRadius
    backgroundOpacity: root.settings.opacity
    selected: root.selected
    closable: root.arrangeable
    label: Layout.tileLabel(root.cardId)
    onCloseRequested: root.hideRequested(root.cardId)
  }

  Component {
    id: calendarComponent
    Framed {
      readonly property var next: root.hub && root.hub.calendar ? root.hub.calendar.next : null
      glyph: "󰃭"
      value: next ? Calendar.timeLabel(next, root.settings.timeFormat) : "—"
      caption: next ? next.title : "nothing soon"
    }
  }

  // The tile shows how much is written and the first line of it; editing is
  // the card's job.
  Component {
    id: notesComponent
    Framed {
      readonly property string body: root.hub && root.hub.notes ? root.hub.notes.text : ""
      glyph: "󰎚"
      value: String(Notes.lines(body).length)
      caption: Notes.firstLine(body) || "empty"
    }
  }

  // The fullest disk is the one worth a glance; the ring is how full it is.
  Component {
    id: storageComponent
    Framed {
      readonly property var storage: root.hub ? root.hub.storage : null
      readonly property var disk: storage && storage.disks.length > 0 ? storage.disks[0] : null
      glyph: "󰋊"
      value: disk ? Math.round(Storage.fraction(disk) * 100) + "%" : "\u2014"
      caption: storage ? "󰁅 " + Storage.rate(storage.down) : ""
      fraction: disk ? Storage.fraction(disk) : -1
      alert: !!disk && Storage.fraction(disk) > 0.9
    }
  }

  // The ring runs round the hour, so the tile reads as a clock at a glance.
  Component {
    id: clockComponent
    Framed {
      readonly property date here: new Date(root.hub && root.hub.clock ? root.hub.clock.now : Date.now())
      glyph: "󰥔"
      value: WorldClock.time(here, root.settings.timeFormat, false)
      caption: WorldClock.longDate(here).split(",")[0]
      fraction: here.getMinutes() / 60
    }
  }

  // Today's range is the ring: how far between the low and the high it is now.
  Component {
    id: weatherComponent
    Framed {
      readonly property var weather: root.hub ? root.hub.weather : null
      readonly property var now: weather ? weather.current : null
      readonly property var today: weather && weather.days.length > 0 ? weather.days[0] : null
      glyph: now ? Weather.glyph(now.code, now.day) : "󰖕"
      value: now ? Weather.degrees(now.temperature) : "\u2014"
      caption: now ? Weather.describe(now.code) : (weather && (weather.configured || weather.locating) ? "\u2026" : "no location")
      fraction: now && today && today.high > today.low
        ? Math.max(0, Math.min(1, (now.temperature - today.low) / (today.high - today.low))) : -1
    }
  }

  // One button: the first shortcut in the list, a click away.
  Component {
    id: shortcutsComponent
    Framed {
      readonly property var shortcuts: root.hub ? root.hub.shortcuts : null
      readonly property string first: shortcuts && shortcuts.ids.length > 0 ? shortcuts.ids[0] : ""
      readonly property var action: Shortcuts.action(first)
      glyph: action ? action.glyph : "󰉁"
      caption: action ? action.label : "none"
      interactive: action !== null
      onActivated: shortcuts.run(first)
    }
  }

  // The picture itself, where the other tiles draw a ring.
  Component {
    id: photosComponent
    Framed {
      id: photoTile
      readonly property var photos: root.hub ? root.hub.photos : null
      readonly property string path: photos ? photos.shownPath : ""
      glyph: "󰋩"
      caption: photos && photos.count > 0 ? photos.count + (photos.count === 1 ? " picture" : " pictures") : "none"
      artwork: path === "" ? null : pictureComponent
      readonly property Component pictureComponent: Component {
        Item {
          clip: true
          Image {
            anchors.fill: parent
            source: photoTile.path
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            autoTransform: true
            cache: false
            sourceSize.width: Math.max(32, Math.round(width * 1.5))
            sourceSize.height: Math.max(32, Math.round(height * 1.5))
          }
        }
      }
    }
  }
}
