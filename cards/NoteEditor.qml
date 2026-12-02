import QtQuick
import qs.Commons
import qs.Commons as Commons

// The notes card's editor: a scrolling plain-text field that asks for the
// keyboard until it has it, and says when it is done with — Escape, or focus
// gone elsewhere for a moment, which is a click anywhere else.
Rectangle {
  id: root

  property bool editing: false
  property int maxLines: 8
  property real lineHeight: 16
  property color foreground: Commons.Color.popups.text
  property string fontFamily: Style.font.family
  property int focusTries: 0

  signal edited(string text)
  signal finished()

  // Fills the field and starts asking for focus.
  function begin(text) {
    editor.hadFocus = false
    editor.text = text
    focusTries = 0
    focusRetry.restart()
  }

  height: root.maxLines * root.lineHeight + 2 * Style.spacing.sm
  visible: root.editing
  radius: Style.cornerRadius
  color: Util.alpha(Commons.Color.popups.text, 0.05)
  border.color: Util.alpha(Commons.Color.accent, 0.6)
  border.width: Math.max(1, Style.space(1))

  Flickable {
    id: scroller
    anchors.fill: parent
    anchors.margins: Style.spacing.sm
    contentWidth: width
    contentHeight: editor.implicitHeight
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    TextEdit {
      id: editor
      width: scroller.width
      textFormat: TextEdit.PlainText
      wrapMode: TextEdit.Wrap
      color: root.foreground
      selectionColor: Util.alpha(Commons.Color.accent, 0.4)
      font.family: root.fontFamily
      font.pixelSize: Style.font.bodySmall
      // Filled when editing starts, and pushed back to the service as it
      // changes; the service saves after a pause.
      onTextChanged: if (root.editing) root.edited(text)
      onCursorRectangleChanged: {
        if (cursorRectangle.y < scroller.contentY) scroller.contentY = cursorRectangle.y
        else if (cursorRectangle.y + cursorRectangle.height > scroller.contentY + scroller.height)
          scroller.contentY = cursorRectangle.y + cursorRectangle.height - scroller.height
      }
      Keys.onEscapePressed: root.finished()
      // Clicking away is "done", once the editor has actually held focus: the
      // desktop layer is given the keyboard a moment after it asks.
      property bool hadFocus: false
      onActiveFocusChanged: {
        if (activeFocus) hadFocus = true
        else if (hadFocus) focusWatch.restart()
      }
    }
  }

  // The keyboard reaches the desktop layer a moment after it is asked for, so
  // the editor asks for focus again until it has it, for about a second.
  Timer {
    id: focusRetry
    interval: 60
    repeat: true
    onTriggered: {
      if (!root.editing || editor.activeFocus || ++root.focusTries > 16) stop()
      else editor.forceActiveFocus()
    }
  }

  Timer {
    id: focusWatch
    interval: 150
    onTriggered: if (root.editing && editor.hadFocus && !editor.activeFocus) root.finished()
  }
}
