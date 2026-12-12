import QtQuick

// Re-places a desktop surface whose monitor moved within the layout.
//
// Hyprland can leave a mapped layer surface at its old global position when
// its monitor moves (undocking a laptop shifts the external screen to x = 0),
// so the cards draw at the old offset or off screen until they are unmapped
// and mapped again. This watches the screen's origin and, once it settles,
// pulses `remapping`; the window folds that into `visible`.
//
// Omarchy 4.5 shipped the same idea as qs.Ui.ScreenMoveRemap and 4.6 dropped
// it, so the plugin keeps its own, under a name of its own.
Item {
  id: root

  required property var window
  readonly property var screen: window ? window.screen : null
  property bool remapping: false

  visible: false

  // A reshuffle can move the monitor more than once: one pulse, once it lands.
  Timer { id: settle; interval: 200; onTriggered: root.remapping = true }
  // Unmapped for a beat, so the compositor does not fold unmap and map into nothing.
  Timer { interval: 50; running: root.remapping; onTriggered: root.remapping = false }

  Connections {
    target: root.screen
    function onXChanged() { settle.restart() }
    function onYChanged() { settle.restart() }
  }
}
