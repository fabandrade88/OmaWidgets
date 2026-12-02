import QtQuick
import qs.Commons
import "../model/Settings.js" as Settings

// The options of the cards added after the first six, one folding section per
// card, each shown only while its card is switched on. The rows are the same
// ones the card shows behind its gear (CardOptions), so the two never drift.
// Emits intents, like the rest of the popup; the bar widget makes the write.
Column {
  id: root

  required property var config

  signal optionChanged(string key, var value)

  function showing(id) {
    return !!config.cards && config.cards.indexOf(id) !== -1
  }

  spacing: Style.spacing.md
  // Nothing to show takes no room, not even the panel's spacing around it.
  visible: implicitHeight > 0

  Repeater {
    model: [
      { id: Settings.CARD_CALENDAR, title: "Calendar" },
      { id: Settings.CARD_CLOCK, title: "Clock" },
      { id: Settings.CARD_WEATHER, title: "Weather" },
      { id: Settings.CARD_PHOTOS, title: "Photos" },
      { id: Settings.CARD_SHORTCUTS, title: "Shortcuts" }
    ]

    ExpanderSection {
      required property var modelData
      width: root.width
      visible: root.showing(modelData.id)
      title: modelData.title
      summary: root.summary(modelData.id)

      CardOptions {
        width: parent.width
        cardId: modelData.id
        config: root.config
        onOptionChanged: function (key, value) { root.optionChanged(key, value) }
      }
    }
  }

  // What a folded section says it is set to.
  function summary(id) {
    var c = config
    if (id === Settings.CARD_CALENDAR)
      return (c.calendarPath || "usual folders") + " · " + c.calendarDays + (c.calendarDays === 1 ? " day" : " days")
    if (id === Settings.CARD_CLOCK)
      return c.clockZones.length === 0 ? "local time" : c.clockZones.join(", ")
    if (id === Settings.CARD_WEATHER)
      return c.weatherPlace || (c.weatherLocation === "" ? "from your time zone" : c.weatherLocation)
    if (id === Settings.CARD_PHOTOS)
      return (c.photosPath || "~/Pictures") + " · every " + c.photosMinutes + "m"
    if (id === Settings.CARD_SHORTCUTS)
      return c.shortcuts.length + (c.shortcuts.length === 1 ? " action" : " actions")
    return ""
  }
}
