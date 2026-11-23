import QtQuick
import qs.Commons
import "../model/Weather.js" as Weather

// Now, and the days ahead, for the one place the user named.
Card {
  id: root

  property var weather: null
  property var config: ({})
  property int maxDays: 5

  readonly property var now: weather ? weather.current : null
  readonly property var days: weather ? weather.days.slice(0, maxDays) : []
  readonly property string units: config.weatherUnits || "metric"

  title: config.weatherPlace ? config.weatherPlace : "Weather"
  glyph: now ? Weather.glyph(now.code, now.day) : "󰖕"
  meta: !weather || !weather.configured ? "no location set"
    : now ? Weather.describe(now.code) : (weather.error !== "" ? weather.error : "asking Open-Meteo…")

  Text {
    textFormat: Text.PlainText
    width: parent.width
    visible: !root.weather || !root.weather.configured
    text: "Press the gear, or right-click, to set where: a latitude and longitude, such as 52.52, 13.41. "
      + "Only those numbers, rounded to about a kilometre, are sent to Open-Meteo."
    color: root.dim
    font.family: root.fontFamily
    font.pixelSize: Style.font.caption
    wrapMode: Text.WordWrap
  }

  Row {
    width: parent.width
    visible: root.now !== null
    spacing: Style.spacing.lg

    Text {
      id: bigGlyph
      textFormat: Text.PlainText
      text: root.now ? Weather.glyph(root.now.code, root.now.day) : ""
      color: Color.accent
      font.family: root.fontFamily
      font.pixelSize: Style.font.display * 1.4
      anchors.verticalCenter: parent.verticalCenter
    }

    Column {
      width: parent.width - bigGlyph.width - parent.spacing
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.spacing.xs

      Text {
        textFormat: Text.PlainText
        text: root.now ? Weather.degrees(root.now.temperature) : ""
        color: root.foreground
        font.family: root.fontFamily
        font.pixelSize: Style.font.display
        font.bold: true
      }

      Text {
        textFormat: Text.PlainText
        width: parent.width
        text: root.now ? "feels " + Weather.degrees(root.now.feelsLike) + " · "
          + Weather.wind(root.now.wind, root.units)
          + (root.now.humidity !== null ? " · " + Math.round(root.now.humidity) + "%" : "") : ""
        color: root.dim
        font.family: root.fontFamily
        font.pixelSize: Style.font.caption
        elide: Text.ElideRight
      }
    }
  }

  Repeater {
    model: root.days

    Item {
      id: dayRow
      required property var modelData
      required property int index
      width: parent.width
      implicitHeight: dayText.implicitHeight

      Text {
        id: dayText
        textFormat: Text.PlainText
        width: parent.width * 0.3
        text: Weather.dayName(dayRow.modelData.date, dayRow.index)
        color: root.foreground
        font.family: root.fontFamily
        font.pixelSize: Style.font.bodySmall
      }

      Text {
        textFormat: Text.PlainText
        x: parent.width * 0.3
        text: Weather.glyph(dayRow.modelData.code, true)
          + (dayRow.modelData.rain !== null && dayRow.modelData.rain >= 20 ? " " + Math.round(dayRow.modelData.rain) + "%" : "")
        color: root.dim
        font.family: root.fontFamily
        font.pixelSize: Style.font.bodySmall
      }

      Text {
        textFormat: Text.PlainText
        anchors.right: parent.right
        text: Weather.degrees(dayRow.modelData.low) + "  " + Weather.degrees(dayRow.modelData.high)
        color: root.foreground
        font.family: root.fontFamily
        font.pixelSize: Style.font.bodySmall
        font.bold: true
      }
    }
  }
}
