import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// A labelled text field for a setting that is a folder, a place or a list of
// names. What is typed is only a draft until Enter, leaving the field, or the
// card's Done: then, if it passes `accepts`, it is sent; if not, it turns red
// and says why, and nothing is written.
Column {
  id: root

  property string label: ""
  property string description: ""
  property string placeholderText: ""
  // The saved value. The field follows it whenever it is not being typed in.
  property string value: ""
  property var accepts: function (text) { return true }
  property string problem: "Not something this setting can hold."

  signal committed(string text)
  signal dismissed()

  readonly property color foreground: Commons.Color.popups.text
  readonly property color dim: Qt.darker(foreground, 1.45)
  readonly property bool valid: accepts(field.text)

  function commit() {
    if (valid && field.text.trim() !== value) root.committed(field.text.trim())
  }

  onValueChanged: if (!field.activeFocus) field.text = value
  Component.onCompleted: field.text = value

  width: parent ? parent.width : implicitWidth
  spacing: Style.space(3)

  Text {
    textFormat: Text.PlainText
    width: parent.width
    text: root.label
    color: root.foreground
    font.family: Style.font.family
    font.pixelSize: Style.font.body
    elide: Text.ElideRight
  }

  TextField {
    id: field
    width: parent.width
    placeholderText: root.placeholderText
    foreground: root.valid ? root.foreground : Commons.Color.urgent
    // Settings never need more than this, and a pasted novel is not a path.
    maximumLength: 200
    onAccepted: root.commit()
    onEditingFinished: root.commit()
    Keys.onEscapePressed: {
      field.text = root.value
      root.dismissed()
    }
  }

  Text {
    textFormat: Text.PlainText
    width: parent.width
    visible: text !== ""
    text: root.valid ? root.description : root.problem
    color: root.valid ? root.dim : Commons.Color.urgent
    font.family: Style.font.family
    font.pixelSize: Style.font.caption
    wrapMode: Text.WordWrap
  }
}
