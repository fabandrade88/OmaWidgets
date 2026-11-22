import QtQuick
import qs.Commons
import "../model/Storage.js" as Storage

// How full each disk is, and how fast the network is going: the two readings
// the performance card leaves out.
Card {
  id: root

  property var storage: null
  property var config: ({})
  property int maxDisks: 3
  property bool showGraphs: true

  readonly property var disks: storage ? storage.disks.slice(0, maxDisks) : []
  readonly property real down: storage ? storage.down : -1
  readonly property real up: storage ? storage.up : -1

  title: "Disks & network"
  glyph: "󰋊"
  meta: (storage && storage.disks.length > 0
    ? storage.disks.length + (storage.disks.length === 1 ? " disk" : " disks") : "no disks read")
    + " · 󰁅 " + Storage.rate(down)

  Repeater {
    model: root.disks

    MetricRow {
      required property var modelData
      // A mount point is foreign text, shown plainly by MetricRow.
      label: Storage.label(modelData).toUpperCase()
      value: Math.round(Storage.fraction(modelData) * 100) + "%"
      detail: Storage.bytes(modelData.avail) + " free"
      fraction: Storage.fraction(modelData)
      alert: Storage.fraction(modelData) > 0.9
    }
  }

  Row {
    width: parent.width
    spacing: Style.spacing.md

    Repeater {
      model: [
        { glyph: "󰁅", label: "DOWN", value: root.down, history: root.storage ? root.storage.downHistory : [] },
        { glyph: "󰁝", label: "UP", value: root.up, history: root.storage ? root.storage.upHistory : [] }
      ]

      Column {
        required property var modelData
        width: (parent.width - parent.spacing) / 2
        spacing: Style.spacing.xs

        Text {
          textFormat: Text.PlainText
          width: parent.width
          text: modelData.glyph + " " + Storage.rate(modelData.value)
          color: root.foreground
          font.family: root.fontFamily
          font.pixelSize: Style.font.bodySmall
          font.bold: true
          elide: Text.ElideRight
        }

        HistoryGraph {
          width: parent.width
          visible: root.showGraphs
          height: Style.space(22)
          series: Storage.scaled(modelData.history)
        }
      }
    }
  }
}
