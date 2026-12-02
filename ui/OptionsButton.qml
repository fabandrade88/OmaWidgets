import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// The small gear that appears on a card with options when you hover it, and
// turns into a check while the options are showing. The same shape as the
// close button beside it, so the two read as a pair.
BorderSurface {
  id: root

  property bool shown: false
  property bool open: false

  signal activated()

  readonly property real diameter: Math.max(Style.space(18), Style.font.body + Style.spacing.xs)

  width: diameter
  height: diameter
  radius: diameter / 2
  color: mouse.containsMouse || open ? Commons.Color.accent : Util.alpha(Commons.Color.popups.background, 0.92)
  borderSpec: Border.flat(mouse.containsMouse || open ? Commons.Color.accent
    : Util.alpha(Commons.Color.popups.text, 0.35), 1)

  opacity: shown || open ? 1 : 0
  visible: opacity > 0
  Behavior on opacity { NumberAnimation { duration: 120 } }

  Text {
    anchors.centerIn: parent
    textFormat: Text.PlainText
    text: root.open ? "󰄬" : "󰒓"
    color: mouse.containsMouse || root.open ? Commons.Color.popups.background : Commons.Color.popups.text
    font.family: Style.font.family
    font.pixelSize: root.diameter * 0.62
  }

  MouseArea {
    id: mouse
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: root.activated()
  }
}
