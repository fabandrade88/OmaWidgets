import QtQuick
import "../model/Calendar.js" as Calendar
import "../model/Layout.js" as Layout
import "../model/Notes.js" as Notes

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
}
