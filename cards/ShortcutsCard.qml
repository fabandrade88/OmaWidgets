import QtQuick
import qs.Commons
import qs.Commons as Commons
import "../model/Shortcuts.js" as Shortcuts

// A few buttons for the things people reach for: a terminal, a screenshot,
// the lock. Each runs one Omarchy command from a fixed table.
Card {
  id: root

  property var shortcuts: null
  property int columns: 3

  readonly property var ids: shortcuts ? shortcuts.ids : []

  title: "Shortcuts"
  glyph: "󰉁"
  meta: ids.length + (ids.length === 1 ? " action" : " actions")

  Grid {
    id: grid
    width: parent.width
    columns: root.columns
    spacing: Style.spacing.sm

    Repeater {
      model: root.ids

      Rectangle {
        id: button
        required property string modelData
        readonly property var action: Shortcuts.action(modelData)
        width: (grid.width - grid.spacing * (grid.columns - 1)) / grid.columns
        height: Style.space(52)
        radius: Style.cornerRadius
        color: mouse.containsMouse ? Util.alpha(Commons.Color.accent, 0.22) : Util.alpha(root.foreground, 0.06)
        border.color: Util.alpha(root.foreground, 0.14)
        border.width: Math.max(1, Style.space(1))

        Column {
          anchors.centerIn: parent
          width: parent.width - Style.spacing.sm * 2
          spacing: Style.spacing.xs

          Text {
            textFormat: Text.PlainText
            anchors.horizontalCenter: parent.horizontalCenter
            text: button.action ? button.action.glyph : ""
            color: mouse.containsMouse ? Commons.Color.accent : root.foreground
            font.family: root.fontFamily
            font.pixelSize: Style.font.title
          }

          Text {
            textFormat: Text.PlainText
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: button.action ? button.action.label : ""
            color: root.dim
            font.family: root.fontFamily
            font.pixelSize: Style.font.caption
            elide: Text.ElideRight
          }
        }

        MouseArea {
          id: mouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: if (root.shortcuts) root.shortcuts.run(button.modelData)
        }
      }
    }
  }
}
