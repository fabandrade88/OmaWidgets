import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "../model/Notes.js" as Notes

// Sticky notes: free text on the desktop, one Markdown file per note in the
// plugin's own notes folder. The card lists them; a press opens one.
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
  // A note is open; otherwise the list is shown.
  property bool opened: false
  // Deleting takes a second press within a few seconds; the first only arms it.
  property bool armed: false
  readonly property string body: notes ? notes.text : ""
  readonly property int count: notes ? notes.names.length : 0
  readonly property bool hasNote: !!notes && notes.current !== ""
  readonly property bool listing: !opened && !editing && count > 0
  onCountChanged: if (count === 0) opened = false

  // The note being typed into. What the editor sends is for this note only,
  // and if another one is opened under it the editing stops.
  property string editingName: ""

  property var counted: null // the notes service this card counts itself editing in
  function uncount() { if (counted) counted.editors = Math.max(0, counted.editors - 1); counted = null }

  function startEditing() {
    editingName = notes.current
    noteEditor.begin(root.body)
    root.opened = true
    root.editing = true
  }

  readonly property real lineHeight: Math.ceil(Style.font.bodySmall * 1.45)

  onEditingChanged: {
    root.composingChanged(editing)
    // One count per card, taken back from the service it was given to.
    if (editing) { counted = notes; if (counted) counted.editors++ }
    else uncount()
    if (!editing && notes) notes.saveNow()
  }
  Component.onDestruction: if (editing) {
    root.composingChanged(false)
    uncount()
  }

  title: "Notes"
  glyph: "󰎚"
  meta: opened && notes && notes.saveFailed ? "could not save, kept here"
    : opened && notes && notes.foreign ? "not plain UTF-8, shown only"
    : opened && notes && notes.oversized ? "file too large to edit"
    : opened && notes && notes.conflictOf !== "" ? notes.conflictOf + " changed elsewhere; yours is here"
    : opened ? (Notes.title(body) || "untitled")
    : count === 0 ? "no notes" : count + (count === 1 ? " note" : " notes")

  NoteList {
    width: parent.width
    visible: root.listing
    entries: root.notes ? root.notes.entries : []
    maxRows: root.maxLines
    foreground: root.foreground
    dim: root.dim
    fontFamily: root.fontFamily
    onPicked: function (name) {
      root.notes.show(name)
      root.opened = true
    }
  }

  Text {
    textFormat: Text.PlainText
    width: parent.width
    visible: !root.editing && (root.opened || root.count === 0)
    // Whatever is in the file is shown as text and only as text.
    text: root.opened ? (root.body !== "" ? root.body : "Empty. Press the pencil to write.")
      : "No notes yet. Press + to start one. Each is saved as a .md file in the folder the folder button opens."
    color: root.opened && root.body !== "" ? root.foreground : root.dim
    font.family: root.fontFamily
    font.pixelSize: Style.font.bodySmall
    lineHeight: root.lineHeight
    lineHeightMode: Text.FixedHeight
    wrapMode: Text.Wrap
    maximumLineCount: root.maxLines
    elide: Text.ElideRight
  }

  NoteEditor {
    id: noteEditor
    width: parent.width
    editing: root.editing
    maxLines: root.maxLines
    lineHeight: root.lineHeight
    foreground: root.foreground
    fontFamily: root.fontFamily
    onEdited: function (text) { if (root.notes) root.notes.setText(text, root.editingName) }
    onFinished: root.editing = false
  }

  Row {
    anchors.horizontalCenter: parent.horizontalCenter
    spacing: Style.spacing.sm
    visible: !!root.notes

    // Inside the row: a card's own children must all be items.
    Timer { id: disarm; interval: 3000; onTriggered: root.armed = false }
    Connections {
      target: root.notes
      function onCurrentChanged() { if (root.editing && root.notes.current !== root.editingName) root.editing = false }
    }

    PanelActionButton {
      visible: root.opened && !root.editing
      iconText: "󰁍"
      tooltipText: "All notes"
      foreground: root.foreground
      bordered: true
      onClicked: {
        root.armed = false
        root.notes.release()
        root.opened = false
      }
    }

    PanelActionButton {
      // A file too large to edit can still be opened from its folder.
      visible: root.opened && root.hasNote && root.notes.loaded && !root.notes.oversized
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
      visible: !root.editing && !root.opened
      iconText: "󰉋"
      tooltipText: "Open the folder: " + (root.notes ? root.notes.shownDir : "")
      foreground: root.foreground
      bordered: true
      onClicked: root.notes.openFolder()
    }

    PanelActionButton {
      visible: root.opened && !root.editing && root.hasNote
      iconText: "󰩺"
      tooltipText: root.armed ? "Press again to move it to the Trash" : "Delete this note"
      foreground: root.armed ? Commons.Color.urgent : root.foreground
      bordered: true
      onClicked: {
        if (!root.armed) { root.armed = true; disarm.restart(); return }
        root.armed = false
        root.notes.removeCurrent()
        root.opened = false
      }
    }
  }
}
