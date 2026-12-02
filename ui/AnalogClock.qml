import QtQuick
import qs.Commons
import qs.Commons as Commons
import "../model/WorldClock.js" as WorldClock

// A clock face: twelve marks and three hands, drawn from rectangles rather than
// a Canvas, so a tick only rotates three items and the scene graph does the
// rest on the GPU.
Item {
  id: root

  property var date: new Date()
  property bool seconds: false
  property color foreground: Commons.Color.popups.text
  property color accent: Commons.Color.accent

  readonly property var angles: WorldClock.hands(date)
  readonly property real radius: Math.min(width, height) / 2

  implicitWidth: Style.space(84)
  implicitHeight: implicitWidth

  Rectangle {
    anchors.fill: parent
    radius: width / 2
    color: Util.alpha(root.foreground, 0.04)
    border.color: Util.alpha(root.foreground, 0.25)
    border.width: Math.max(1, Style.space(1))
  }

  Repeater {
    model: 12

    Rectangle {
      required property int index
      readonly property bool major: index % 3 === 0
      width: Math.max(1, Style.space(major ? 2 : 1))
      height: root.radius * (major ? 0.16 : 0.09)
      x: root.width / 2 - width / 2
      y: root.height / 2 - root.radius * 0.9
      color: Util.alpha(root.foreground, major ? 0.8 : 0.4)
      transform: Rotation {
        origin.x: width / 2
        origin.y: root.radius * 0.9
        angle: index * 30
      }
    }
  }

  component Hand: Rectangle {
    property real angle: 0
    property real length: 0.5
    width: Math.max(2, Style.space(2))
    height: root.radius * length
    radius: width / 2
    x: root.width / 2 - width / 2
    y: root.height / 2 - height
    antialiasing: true
    rotation: angle
    transformOrigin: Item.Bottom
  }

  Hand { angle: root.angles.hour; length: 0.5; color: root.foreground; width: Math.max(3, Style.space(3)) }
  Hand { angle: root.angles.minute; length: 0.75; color: root.foreground }
  Hand { visible: root.seconds; angle: root.angles.second; length: 0.82; color: root.accent; width: Math.max(1, Style.space(1)) }

  Rectangle {
    width: Math.max(5, Style.space(5))
    height: width
    radius: width / 2
    anchors.centerIn: parent
    color: root.accent
  }
}
