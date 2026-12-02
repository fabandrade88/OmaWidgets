import QtQuick
import Quickshell.Io

// The `omawidgets` IPC target, split out of Service.qml so the service reads as
// what it owns rather than as a list of remote-control verbs.
//
// Everything here is a thin call onto the service; nothing decides anything.
Item {
  id: root

  required property var service

  IpcHandler {
    target: "omawidgets"

    // Summons the overlay. `omarchy-shell shell toggle <plugin-id> '{}'` does the
    // same thing; this target exists so a Hyprland keybind can read plainly.
    function toggle(): string { return root.service.toggleOverlay() ? "ok" : "unavailable" }
    function show(): string { return root.service.shell && root.service.shell.summon(root.service.pluginId, "{}") ? "ok" : "unavailable" }
    function hide(): string { return root.service.hideOverlay() ? "ok" : "unavailable" }
    function refresh(): string { root.service.refresh(); return "ok" }

    // Arranging the desktop. Selection happens by clicking a widget; these are
    // what a keybind calls once one is selected.
    function hideSelected(): string {
      var hidden = root.service.arranger.hideSelected()
      return hidden === "" ? "nothing selected" : hidden
    }
    function selected(): string { return root.service.arranger.selectedCard }
    function deselect(): string { root.service.arranger.deselect(); return "ok" }
    function select(id: string): string { root.service.arranger.select(id); return root.service.arranger.selectedCard }
    function selectNext(): string { return root.service.arranger.selectStep(1) }
    function selectPrevious(): string { return root.service.arranger.selectStep(-1) }
    function moveSelectedForward(): string { return root.service.arranger.moveSelected(1) ? "ok" : "nothing selected" }
    function moveSelectedBack(): string { return root.service.arranger.moveSelected(-1) ? "ok" : "nothing selected" }
    // One cell at a time on the tile grid, pushing what it lands on down.
    function moveSelectedLeft(): string { return root.service.arranger.nudgeSelected(-1, 0) }
    function moveSelectedRight(): string { return root.service.arranger.nudgeSelected(1, 0) }
    function moveSelectedUp(): string { return root.service.arranger.nudgeSelected(0, -1) }
    function moveSelectedDown(): string { return root.service.arranger.nudgeSelected(0, 1) }
    // The next size the selected tile offers, the keyboard's right-click.
    function resizeSelected(): string { return root.service.arranger.resizeSelected() }

    // What the media card is showing, for a status line or a script.
    function nowPlaying(): string {
      if (!root.service.media.hasMedia) return root.service.media.anyPlayerRunning ? "no track" : "no player"
      var track = root.service.media.track
      return (track.isPlaying ? "playing" : "paused") + "\t" + track.title + "\t" + track.artist
    }

    function playPause(): string { root.service.media.toggle(); return "ok" }
    function nextTrack(): string { root.service.media.next(); return "ok" }
    function previousTrack(): string { root.service.media.previous(); return "ok" }

    // The to-do list and the Pomodoro clock, for a keybind or a script.
    function addTodo(text: string): string { return root.service.todos.add(text, 0) ? "ok" : "empty" }
    function todos(): string {
      var c = root.service.todos.counts
      return c.open + " open\t" + c.done + " done\t" + c.archived + " archived"
    }
    function pomodoro(): string {
      var t = root.service.todos
      return (t.running ? "running" : "paused") + "\t" + t.phase + "\t" + t.remainingLabel
    }
    function startPomodoro(): string { root.service.todos.toggleRunning(); return root.service.todos.running ? "running" : "paused" }
    function skipPhase(): string { root.service.todos.skip(); return root.service.todos.phase }
    // Starts one phase by name — focus, short or long — the way the card's
    // three buttons do. An unknown name changes nothing and says so.
    function startPhase(name: string): string {
      root.service.todos.startPhase(name)
      return root.service.todos.phase === name ? root.service.todos.phase : "unknown phase"
    }
    function testAlarm(): string { root.service.todos.alarm("focus"); return "ok" }

    // The calendar card's next event, for a status line or a script.
    function nextEvent(): string {
      var cal = root.service.widgets.calendar
      var next = cal.next
      if (!next) return cal.loaded ? "nothing" : "not loaded"
      return next.title + "\t" + new Date(next.start).toISOString() + "\t" + (next.allDay ? "all day" : "timed")
    }

    // The notes card: read the note shown, list them, start one, or add a line
    // to the one shown without opening anything.
    function note(): string { return root.service.widgets.notes.text }
    function notes(): string { return root.service.widgets.notes.names.join("\n") }
    // Neither interrupts a note being typed into; a new one also waits while
    // a hundred are listed, so a loop on this verb cannot fill the disk.
    function newNote(text: string): string {
      var notes = root.service.widgets.notes
      if (!notes.usable) return "unavailable"
      if (notes.editing) return "busy"
      if (notes.names.length >= 100) return "full"
      notes.newNote(text)
      return notes.current
    }
    function appendNote(text: string): string {
      var notes = root.service.widgets.notes
      if (notes.editing) return "busy"
      if (notes.current !== "" && (!notes.loaded || notes.oversized)) return "unavailable"
      var before = notes.text
      if (!notes.append(text)) return "unavailable"
      return notes.text === before ? "empty" : "ok"
    }

    // The storage card: each disk as mount, used and total bytes; the network
    // as bytes a second down and up.
    function disks(): string {
      var s = root.service.widgets.storage
      return s.disks.map(function (d) { return d.target + "\t" + d.used + "\t" + (d.used + d.avail) }).join("\n")
    }
    function network(): string {
      var s = root.service.widgets.storage
      return Math.round(s.down) + "\t" + Math.round(s.up)
    }

    // The clock card's other places: "zone  offset in minutes" per line.
    function worldClock(): string {
      var c = root.service.widgets.clock
      return c.zones.map(function (z, i) {
        var o = i < c.offsets.length ? c.offsets[i] : null
        return z + "\t" + (o === null ? "unknown" : o)
      }).join("\n")
    }

    // The weather card's reading: temperature, WMO code and place, or the error.
    function weather(): string {
      var w = root.service.widgets.weather
      if (!w.configured) return w.error || (w.locating ? "locating" : "no location")
      return w.current ? w.current.temperature + "\t" + w.current.code + "\t" + w.placeName : (w.error || "waiting")
    }

    // The photo frame: the picture shown, and a step to the next.
    function photo(): string { return root.service.widgets.photos.current }
    function nextPhoto(): string { root.service.widgets.photos.next(); return root.service.widgets.photos.current }

    // The shortcuts card, by id from its fixed table: never a command.
    function shortcuts(): string { return root.service.widgets.shortcuts.ids.join("\n") }
    function runShortcut(id: string): string { return root.service.widgets.shortcuts.run(id) ? "ok" : "unknown" }

    // What is installed, what is published, and what that means. Reading only:
    // installing is `omarchy plugin update`, which shows a diff and asks.
    function version(): string {
      var u = root.service.updates
      return u.installedVersion + "\t" + u.outcome + "\t" + (u.latestVersion || "unknown")
    }
    function checkForUpdate(): string {
      root.service.updates.check(true)
      return "checking"
    }

    // Reads the current profile, and sets it only through the allowlisted path.
    function profile(): string { return root.service.power.activeProfile }
    function setProfile(name: string): string { return root.service.setProfile(name) ? "ok" : "rejected" }
    // Wraps, like tapping the compact tile: one verb reaches every profile.
    function cycleProfile(): string { root.service.cycleProfile(1); return root.service.power.activeProfile }
  }

}
