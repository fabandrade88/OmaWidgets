import QtQuick
import qs.Commons
import "../model/Settings.js" as Settings
import "../model/Shortcuts.js" as Shortcuts

// The options of the cards added after the first six, one folding section per
// card, each shown only while its card is switched on. Emits intents, like the
// rest of the popup; the bar widget makes the write.
//
// Paths and other free text are set in shell.json or over IPC rather than typed
// here: the popup has no text field, and a folder picked wrong is easier to fix
// in a file than in a 320-pixel box.
Column {
  id: root

  required property var config

  signal settingChanged(string key, int value)
  signal textSettingChanged(string key, string value)
  signal flagToggled(string key)

  function showing(id) {
    return !!config.cards && config.cards.indexOf(id) !== -1
  }

  spacing: Style.spacing.md
  // Nothing to show takes no room, not even the panel's spacing around it.
  visible: implicitHeight > 0

  ExpanderSection {
    width: parent.width
    visible: root.showing(Settings.CARD_CALENDAR)
    title: "Calendar"
    summary: root.config.calendarDays + (root.config.calendarDays === 1 ? " day ahead" : " days ahead")

    StepperRow {
      width: parent.width
      label: "Days ahead"
      description: "Events from .ics files in " + (root.config.calendarPath || "~/.local/share/calendars")
        + ". Set calendarPath to read another folder."
      value: root.config.calendarDays
      minimum: 1
      maximum: 31
      onChanged: function (value) { root.settingChanged("calendarDays", value) }
    }
  }

  ExpanderSection {
    width: parent.width
    visible: root.showing(Settings.CARD_CLOCK)
    title: "Clock"
    summary: root.config.clockZones.length === 0 ? "local time"
      : root.config.clockZones.length + (root.config.clockZones.length === 1 ? " other place" : " other places")

    ToggleRow {
      width: parent.width
      label: "Show seconds"
      description: "Redraws the clock every second while it is on screen. Other places: "
        + (root.config.clockZones.length > 0 ? root.config.clockZones.join(", ") : "none")
        + " — set clockZones to IANA names such as Asia/Tokyo."
      checked: root.config.clockSeconds
      onToggled: root.flagToggled("clockSeconds")
    }
  }

  ExpanderSection {
    width: parent.width
    visible: root.showing(Settings.CARD_WEATHER)
    title: "Weather"
    summary: root.config.weatherLocation === "" ? "no location set"
      : (root.config.weatherPlace || root.config.weatherLocation)

    ToggleRow {
      width: parent.width
      label: "Fahrenheit and mph"
      description: (root.config.weatherLocation === ""
        ? "Set weatherLocation to latitude,longitude, such as 52.52,13.41. "
        : "Asking Open-Meteo for " + root.config.weatherLocation + ". ")
        + "Only those numbers, rounded to about a kilometre, leave this machine."
      checked: root.config.weatherUnits === "imperial"
      onToggled: root.textSettingChanged("weatherUnits", checked ? "metric" : "imperial")
    }
  }

  ExpanderSection {
    width: parent.width
    visible: root.showing(Settings.CARD_SHORTCUTS)
    title: "Shortcuts"
    summary: root.config.shortcuts.length + " of " + Shortcuts.MAX_SHORTCUTS

    Repeater {
      model: Shortcuts.IDS
      ToggleRow {
        required property string modelData
        width: parent.width
        label: Shortcuts.action(modelData).label
        checked: root.config.shortcuts.indexOf(modelData) !== -1
        onToggled: root.textSettingChanged("shortcuts", Shortcuts.toggled(root.config.shortcuts, modelData))
      }
    }
  }

  ExpanderSection {
    width: parent.width
    visible: root.showing(Settings.CARD_PHOTOS)
    title: "Photos"
    summary: (root.config.photosPath || "~/Pictures") + " \u00b7 every " + root.config.photosMinutes + "m"

    StepperRow {
      width: parent.width
      label: "Minutes per picture"
      description: "Pictures come from " + (root.config.photosPath || "~/Pictures")
        + " — set photosPath to use another folder."
      value: root.config.photosMinutes
      minimum: 1
      maximum: 120
      onChanged: function (value) { root.settingChanged("photosMinutes", value) }
    }
  }
}
