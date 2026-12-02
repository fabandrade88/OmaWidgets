import QtQuick
import qs.Commons
import qs.Ui
import "../model/Notes.js" as Notes

// Sticky notes: free text on the desktop, one Markdown file per note in the
// plugin's own notes folder, one shown at a time with arrows to the others.
//
// Read-only until the pencil is pressed. Writing needs the keyboard, which the
// desktop layer only takes while something asks for it, so editing is asked
// for with a button and given back with the check, Escape, or a click anywhere
// else — the same bargain as adding a to-do.
Card {
  id: root

  property var notes: null
  property var config: ({})
  // How many lines are drawn; the rest of a long note is elided.
  property int maxLines: 8

  signal composingChanged(bool active)

  property bool editing: false
  // Deleting takes a second press within a few seconds; the first only arms it.
  property bool armed: false
  readonly property string body: notes ? notes.text : ""
  readonly property int count: notes ? notes.names.length : 0
  readonly property bool hasNote: !!notes && notes.current !== ""

  function startEditing() {
    editor.hadFocus = false
    editor.text = root.body
    root.editing = true
  }
  readonly property real lineHeight: Math.ceil(Style.font.bodySmall * 1.45)

  onEditingChanged: {
    root.composingChanged(editing)
    if (editing) Qt.callLater(function () { editor.forceActiveFocus() })
    else if (notes) notes.saveNow()
  }
  Component.onDestruction: if (editing) root.composingChanged(false)

  title: "Notes"
  glyph: "󰎚"
  meta: notes && notes.oversized ? "file too large to edit"
    : count === 0 ? "no notes"
    : (notes.index + 1) + " of " + count + (Notes.title(body) !== "" ? " · " + Notes.title(body) : "")

  Text {
    textFormat: Text.PlainText
    width: parent.width
    visible: !root.editing
    // Whatever is in the file is shown as text and only as text.
    text: root.body !== "" ? root.body
      : root.hasNote ? "Empty. Press the pencil to write."
      : "No notes yet. Press + to start one. Each is saved as a .md file in the folder the folder button opens."
    color: root.body !== "" ? root.foreground : root.dim
    font.family: root.fontFamily
    font.pixelSize: Style.font.bodySmall
    lineHeight: root.lineHeight
    lineHeightMode: Text.FixedHeight
    wrapMode: Text.Wrap
    maximumLineCount: root.maxLines
    elide: Text.ElideRight
  }

  Rectangle {
    width: parent.width
    height: root.maxLines * root.lineHeight + 2 * Style.spacing.sm
    visible: root.editing
    radius: Style.cornerRadius
    color: Util.alpha(Color.popups.text, 0.05)
    border.color: Util.alpha(Color.accent, 0.6)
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
        selectionColor: Util.alpha(Color.accent, 0.4)
        font.family: root.fontFamily
        font.pixelSize: Style.font.bodySmall
        // Filled when editing starts, and pushed back to the service as it
        // changes; the service saves after a pause.
        onTextChanged: if (root.editing && root.notes) root.notes.setText(text)
        onCursorRectangleChanged: {
          if (cursorRectangle.y < scroller.contentY) scroller.contentY = cursorRectangle.y
          else if (cursorRectangle.y + cursorRectangle.height > scroller.contentY + scroller.height)
            scroller.contentY = cursorRectangle.y + cursorRectangle.height - scroller.height
        }
        Keys.onEscapePressed: root.editing = false
        // Clicking away is "done", once the editor has actually held focus: the
        // desktop layer is given the keyboard a moment after it asks.
        property bool hadFocus: false
        onActiveFocusChanged: {
          if (activeFocus) hadFocus = true
          else if (hadFocus) focusWatch.restart()
        }
      }
    }

    Timer {
      id: focusWatch
      interval: 150
      onTriggered: if (root.editing && editor.hadFocus && !editor.activeFocus) root.editing = false
    }
  }

  Row {
    anchors.horizontalCenter: parent.horizontalCenter
    spacing: Style.spacing.sm
    visible: !!root.notes

    // Inside the row: a card's own children must all be items.
    Timer { id: disarm; interval: 3000; onTriggered: root.armed = false }

    PanelActionButton {
      visible: !root.editing && root.count > 1
      iconText: "󰅁"
      tooltipText: "Newer note"
      foreground: root.foreground
      onClicked: { root.armed = false; root.notes.step(-1) }
    }

    PanelActionButton {
      // A file too large to edit can still be opened from its folder.
      visible: root.hasNote && !root.notes.oversized
      iconText: root.editing ? "󰄬" : "󰏫"
      tooltipText: root.editing ? "Done" : "Edit this note"
      foreground: root.foreground
      bordered: true
      onClicked: root.editing ? (root.editing = false) : root.startEditing()
    }

    PanelActionButton {
      visible: !root.editing
      iconText: "󰐕"
      tooltipText: "New note"
      foreground: root.foreground
      bordered: true
      onClicked: {
        root.armed = false
        root.notes.newNote("")
        root.startEditing()
      }
    }

    PanelActionButton {
      visible: !root.editing
      iconText: "󰉋"
      tooltipText: "Open the folder: " + root.notes.shownDir
      foreground: root.foreground
      bordered: true
      onClicked: root.notes.openFolder()
    }

    PanelActionButton {
      visible: !root.editing && root.hasNote
      iconText: "󰩺"
      tooltipText: root.armed ? "Press again to move it to the Trash" : "Delete this note"
      foreground: root.armed ? Color.urgent : root.foreground
      bordered: true
      onClicked: {
        if (!root.armed) { root.armed = true; disarm.restart(); return }
        root.armed = false
        root.notes.removeCurrent()
      }
    }

    PanelActionButton {
      visible: !root.editing && root.count > 1
      iconText: "󰅂"
      tooltipText: "Older note"
      foreground: root.foreground
      onClicked: { root.armed = false; root.notes.step(1) }
    }
  }
}
