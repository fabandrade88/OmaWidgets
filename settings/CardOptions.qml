import QtQuick
import "../model/CardOptions.js" as CardOptions
import "../model/Shortcuts.js" as Shortcuts

// One card's options: the same rows on the card's back, behind its gear, and
// in the bar popup's section for that card. Emits what changed; whoever holds
// it decides how the change is written.
Loader {
  id: root

  property string cardId: ""
  property var config: ({})

  signal optionChanged(string key, var value)
  // Escape in a field: the card turns back round.
  signal dismissed()

  // Sends whatever is typed and not yet sent, before the rows go away.
  function commit() {
    if (item && typeof item.commit === "function") item.commit()
  }

  sourceComponent: {
    if (cardId === "calendar") return calendarOptions
    if (cardId === "clock") return clockOptions
    if (cardId === "weather") return weatherOptions
    if (cardId === "photos") return photosOptions
    if (cardId === "shortcuts") return shortcutsOptions
    return null
  }

  Component {
    id: calendarOptions
    OptionsColumn {
      function commit() { folder.commit() }
      TextRow {
        id: folder
        label: "Folder of .ics files"
        placeholderText: "~/.local/share/calendars"
        description: "Searched three folders deep. Empty reads the usual places."
        problem: "A folder starting with / or ~/, without .. or symbols."
        value: root.config.calendarPath || ""
        accepts: CardOptions.pathOk
        onCommitted: function (text) { root.optionChanged("calendarPath", text) }
        onDismissed: root.dismissed()
      }
      StepperRow {
        label: "Days ahead"
        value: root.config.calendarDays
        minimum: 1
        maximum: 31
        onChanged: function (value) { root.optionChanged("calendarDays", value) }
      }
    }
  }

  Component {
    id: clockOptions
    OptionsColumn {
      function commit() { zones.commit() }
      TextRow {
        id: zones
        label: "Other places"
        placeholderText: "Asia/Tokyo, America/New_York"
        description: "Up to four time zones, by name, separated by commas."
        problem: "Zone names look like Europe/Lisbon: up to four, separated by commas."
        value: CardOptions.zonesText(root.config.clockZones)
        accepts: CardOptions.zonesOk
        onCommitted: function (text) { root.optionChanged("clockZones", CardOptions.parseZones(text)) }
        onDismissed: root.dismissed()
      }
      ToggleRow {
        label: "Show seconds"
        checked: root.config.clockSeconds === true
        onToggled: root.optionChanged("clockSeconds", !root.config.clockSeconds)
      }
    }
  }

  Component {
    id: weatherOptions
    OptionsColumn {
      function commit() { where.commit(); place.commit() }
      TextRow {
        id: where
        label: "City, or latitude and longitude"
        placeholderText: "Automatic, from your time zone"
        description: "Empty uses your time zone's city. Or type a city and its two-letter "
          + "country code, such as Porto, PT or Springfield, US: the code is optional, but "
          + "without it the best-known place of that name is used. Or a latitude and "
          + "longitude, such as 52.52, 13.41."
        problem: "A city and country code, such as Porto, PT; or two numbers, such as 52.52, 13.41."
        value: root.config.weatherLocation || ""
        accepts: CardOptions.locationOk
        onCommitted: function (text) { root.optionChanged("weatherLocation", text) }
        onDismissed: root.dismissed()
      }
      TextRow {
        id: place
        label: "Name shown on the card"
        placeholderText: "Berlin"
        description: "Only a label, instead of the city found: it never leaves this machine."
        value: root.config.weatherPlace || ""
        onCommitted: function (text) { root.optionChanged("weatherPlace", text) }
        onDismissed: root.dismissed()
      }
      ToggleRow {
        label: "Fahrenheit and mph"
        checked: root.config.weatherUnits === "imperial"
        onToggled: root.optionChanged("weatherUnits", checked ? "metric" : "imperial")
      }
    }
  }

  Component {
    id: photosOptions
    OptionsColumn {
      function commit() { folder.commit() }
      TextRow {
        id: folder
        label: "Folder of pictures"
        placeholderText: "~/Pictures"
        description: "Searched three folders deep. Empty uses ~/Pictures."
        problem: "A folder starting with / or ~/, without .. or symbols."
        value: root.config.photosPath || ""
        accepts: CardOptions.pathOk
        onCommitted: function (text) { root.optionChanged("photosPath", text) }
        onDismissed: root.dismissed()
      }
      StepperRow {
        label: "Minutes per picture"
        value: root.config.photosMinutes
        minimum: 1
        maximum: 120
        onChanged: function (value) { root.optionChanged("photosMinutes", value) }
      }
    }
  }

  Component {
    id: shortcutsOptions
    OptionsColumn {
      id: picks
      readonly property var chosen: root.config.shortcuts || []
      Repeater {
        model: Shortcuts.IDS
        ToggleRow {
          required property string modelData
          label: Shortcuts.action(modelData).label
          checked: picks.chosen.indexOf(modelData) !== -1
          // Full means full: an unticked one cannot be added past the limit.
          interactive: checked || picks.chosen.length < Shortcuts.MAX_SHORTCUTS
          opacity: interactive ? 1 : 0.45
          onToggled: root.optionChanged("shortcuts", Shortcuts.toggled(picks.chosen, modelData))
        }
      }
    }
  }
}
