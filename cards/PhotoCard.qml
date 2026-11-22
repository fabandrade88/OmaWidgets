import QtQuick
import qs.Commons
import "../model/Photos.js" as Photos

// A picture from a folder of yours, changing every few minutes. Click it for
// the next one.
Card {
  id: root

  property var photos: null
  property real photoRatio: 0.66

  readonly property string path: photos ? photos.shownPath : ""

  title: "Photos"
  glyph: "󰋩"
  meta: !photos ? "" : photos.count === 0
    ? (photos.listed ? "no pictures in " + photos.folder : "looking…")
    : Photos.name(photos.current) + " · " + photos.count + (photos.count === 1 ? " picture" : " pictures")

  Item {
    width: parent.width
    height: Math.round(width * root.photoRatio)
    clip: true

    Image {
      id: picture
      anchors.fill: parent
      source: root.path
      fillMode: Image.PreserveAspectCrop
      asynchronous: true
      autoTransform: true
      cache: false
      // Decoded at the size it is drawn, not at the camera's: a 12-megapixel
      // photo would otherwise sit in memory at 48 MB for a card this small.
      sourceSize.width: Math.max(64, Math.round(width * 1.5))
      sourceSize.height: Math.max(64, Math.round(height * 1.5))
      opacity: status === Image.Ready ? 1 : 0
      Behavior on opacity { NumberAnimation { duration: 400 } }
    }

    Text {
      anchors.centerIn: parent
      visible: picture.status !== Image.Ready
      textFormat: Text.PlainText
      text: "󰋩"
      color: root.dim
      font.family: root.fontFamily
      font.pixelSize: Style.font.display * 1.5
    }

    MouseArea {
      anchors.fill: parent
      enabled: !!root.photos && root.photos.count > 1
      cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
      onClicked: root.photos.next()
    }
  }
}
