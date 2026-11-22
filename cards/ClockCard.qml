import QtQuick
import qs.Commons
import "../ui"
import "../model/WorldClock.js" as WorldClock

// The time here, on a face and in figures, and the same moment in up to four
// other places. The first thing a Mac desktop shows, and the one widget whose
// reading everyone needs.
Card {
  id: root

  property var clock: null
  property var config: ({})
  property bool showFace: true
  property int maxZones: 4

  readonly property real now: clock ? clock.now : Date.now()
  readonly property date here: new Date(now)
  readonly property bool seconds: config.clockSeconds === true
  readonly property var zones: clock ? clock.zones.slice(0, maxZones) : []

  title: "Clock"
  glyph: "󰥔"
  meta: WorldClock.longDate(here)

  Row {
    width: parent.width
    spacing: Style.spacing.lg

    AnalogClock {
      id: face
      visible: root.showFace
      width: Style.space(84)
      height: width
      date: root.here
      seconds: root.seconds
    }

    Column {
      width: parent.width - (face.visible ? face.width + parent.spacing : 0)
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.spacing.xs

      Text {
        textFormat: Text.PlainText
        width: parent.width
        text: WorldClock.time(root.here, root.config.timeFormat, root.seconds)
        color: root.foreground
        font.family: root.fontFamily
        font.pixelSize: Style.font.display
        font.bold: true
        fontSizeMode: Text.HorizontalFit
        minimumPixelSize: Style.font.title
        elide: Text.ElideRight
      }

      Text {
        textFormat: Text.PlainText
        width: parent.width
        text: "Week " + WorldClock.isoWeek(root.here)
        color: root.dim
        font.family: root.fontFamily
        font.pixelSize: Style.font.caption
        font.bold: true
      }
    }
  }

  Repeater {
    model: root.zones

    Item {
      id: zoneRow
      required property var modelData
      required property int index
      readonly property var offset: root.clock && index < root.clock.offsets.length ? root.clock.offsets[index] : null
      readonly property date there: offset === null ? root.here : WorldClock.shifted(root.now, offset)
      width: parent.width
      implicitHeight: cityText.implicitHeight

      Text {
        id: cityText
        textFormat: Text.PlainText
        anchors.left: parent.left
        width: parent.width - timeText.width - Style.spacing.md
        // The zone came from a setting, shaped like an IANA name or refused.
        text: WorldClock.city(zoneRow.modelData) + "  " + (zoneRow.offset === null ? "unknown zone"
          : [WorldClock.difference(root.now, zoneRow.offset), WorldClock.dayHint(root.now, zoneRow.offset)]
            .filter(function (p) { return p !== "" }).join(" · "))
        color: root.dim
        font.family: root.fontFamily
        font.pixelSize: Style.font.bodySmall
        elide: Text.ElideRight
      }

      Text {
        id: timeText
        textFormat: Text.PlainText
        anchors.right: parent.right
        text: zoneRow.offset === null ? "—" : WorldClock.time(zoneRow.there, root.config.timeFormat, false)
        color: root.foreground
        font.family: root.fontFamily
        font.pixelSize: Style.font.bodySmall
        font.bold: true
      }
    }
  }
}
