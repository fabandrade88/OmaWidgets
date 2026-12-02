import QtQuick
import qs.Commons
import qs.Commons as Commons
import "../model/Calendar.js" as Calendar

// What is coming up, from the .ics files on disk: the next event large, with a
// countdown, and the ones after it by day.
Card {
  id: root

  property var calendar: null
  property var config: ({})
  // How many events follow the one up next. The grid sets it from the tile.
  property int listRows: 5

  readonly property var items: calendar ? calendar.items : []
  readonly property var next: calendar ? calendar.next : null
  readonly property real now: { root.items; return Date.now() }
  readonly property var rest: {
    var out = []
    for (var i = 0; i < items.length && out.length < listRows; i++) if (items[i] !== next) out.push(items[i])
    return out
  }

  title: "Calendar"
  glyph: "󰃭"
  meta: Calendar.dayLabel(now, now, config.dateFormat) + " · "
    + Qt.formatDate(new Date(now), "ddd d MMM")

  Column {
    width: parent.width
    spacing: Style.spacing.xs
    visible: root.next !== null

    Text {
      textFormat: Text.PlainText
      width: parent.width
      // Event titles come from files anyone could have written: plain text,
      // elided, never interpreted.
      text: root.next ? root.next.title : ""
      color: root.foreground
      font.family: root.fontFamily
      font.pixelSize: Style.font.title
      font.bold: true
      elide: Text.ElideRight
    }

    Text {
      textFormat: Text.PlainText
      width: parent.width
      text: root.next ? [
        Calendar.dayLabel(root.next.start, root.now, root.config.dateFormat),
        Calendar.timeLabel(root.next, root.config.timeFormat),
        Calendar.countdown(root.next, root.now),
        root.next.location
      ].filter(function (part) { return part !== "" }).join(" · ") : ""
      color: Commons.Color.accent
      font.family: root.fontFamily
      font.pixelSize: Style.font.caption
      font.bold: true
      elide: Text.ElideRight
    }
  }

  Text {
    textFormat: Text.PlainText
    width: parent.width
    visible: root.next === null
    text: root.calendar && root.calendar.loaded
      ? "Nothing in the next " + root.calendar.days + (root.calendar.days === 1 ? " day." : " days.")
        + " Events come from .ics files in " + (root.config.calendarPath || "~/.local/share/calendars") + "."
      : "Reading calendars…"
    color: root.dim
    font.family: root.fontFamily
    font.pixelSize: Style.font.bodySmall
    wrapMode: Text.WordWrap
  }

  Column {
    width: parent.width
    spacing: Style.spacing.xs
    visible: root.rest.length > 0
    clip: true

    Repeater {
      model: root.rest

      Row {
        id: row
        required property var modelData
        required property int index
        width: parent.width
        spacing: Style.spacing.md

        // The day is said once, on its first event.
        readonly property string day: Calendar.shortDayLabel(modelData.start, root.now, root.config.dateFormat)
        readonly property bool firstOfDay: index === 0
          || Calendar.shortDayLabel(root.rest[index - 1].start, root.now, root.config.dateFormat) !== day

        Text {
          id: when
          textFormat: Text.PlainText
          width: Style.space(104)
          // The font is monospaced, so padding lines the times up.
          text: ((row.firstOfDay ? row.day : "") + "      ").slice(0, 6)
            + Calendar.timeLabel(row.modelData, root.config.timeFormat)
          color: root.dim
          font.family: root.fontFamily
          font.pixelSize: Style.font.caption
          elide: Text.ElideRight
        }

        Text {
          textFormat: Text.PlainText
          width: parent.width - when.width - parent.spacing
          text: row.modelData.title
          color: root.foreground
          font.family: root.fontFamily
          font.pixelSize: Style.font.bodySmall
          elide: Text.ElideRight
        }
      }
    }
  }
}
