import QtQuick
import qs.Commons
import qs.Commons as Commons
import "../model/Notes.js" as Notes

// The notes card's list: each note's first line and when it last changed, the
// newest at the top. A press opens that note.
Column {
  id: root

  property var entries: []
  property int maxRows: 8
  property color foreground: Commons.Color.popups.text
  property color dim: Qt.darker(foreground, 1.45)
  property string fontFamily: Style.font.family

  signal picked(string name)

  spacing: Style.space(2)

  Repeater {
    model: root.entries.slice(0, root.maxRows)

    Rectangle {
      id: row
      required property var modelData
      width: root.width
      height: label.implicitHeight + 2 * Style.spacing.sm
      radius: Style.cornerRadius
      color: hover.hovered ? Util.alpha(Commons.Color.popups.text, 0.08) : "transparent"

      Text {
        id: label
        textFormat: Text.PlainText
        anchors.left: parent.left
        anchors.leftMargin: Style.spacing.sm
        anchors.right: stamp.left
        anchors.rightMargin: Style.spacing.md
        anchors.verticalCenter: parent.verticalCenter
        // Foreign text from a file: plain, one line, elided.
        text: row.modelData.title !== "" ? row.modelData.title : "Untitled"
        color: row.modelData.title !== "" ? root.foreground : root.dim
        font.family: root.fontFamily
        font.pixelSize: Style.font.bodySmall
        elide: Text.ElideRight
      }

      Text {
        id: stamp
        textFormat: Text.PlainText
        anchors.right: parent.right
        anchors.rightMargin: Style.spacing.sm
        anchors.verticalCenter: parent.verticalCenter
        text: Notes.when(row.modelData.modified, Date.now())
        color: root.dim
        font.family: root.fontFamily
        font.pixelSize: Style.font.caption
      }

      HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
      TapHandler { onTapped: root.picked(row.modelData.name) }
    }
  }

  Text {
    textFormat: Text.PlainText
    width: root.width
    visible: root.entries.length > root.maxRows
    text: "and " + (root.entries.length - root.maxRows) + " more in the folder"
    color: root.dim
    font.family: root.fontFamily
    font.pixelSize: Style.font.caption
  }
}
