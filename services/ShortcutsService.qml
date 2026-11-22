import QtQuick
import Quickshell
import "../model/Shortcuts.js" as Shortcuts

// Runs a shortcut: one of the ids in model/Shortcuts.js, as the Omarchy script
// that table names, detached so it outlives nothing here. An id that is not in
// the table runs nothing.
Item {
  id: root

  property var config: ({})

  readonly property string omarchyPath: Quickshell.env("OMARCHY_PATH") || ""
  readonly property var ids: Shortcuts.list(config.shortcuts)

  property string lastRun: ""

  function run(id) {
    var argv = Shortcuts.command(id, omarchyPath)
    if (argv.length === 0) return false
    Quickshell.execDetached(argv)
    lastRun = id
    return true
  }
}
