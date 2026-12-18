import QtQuick
import omatro

// Btrfs Snapshot rolling a lost blind back: the screen rewinds like a
// tape, tracking bands rushing up and a tape deck's ◀◀ in a corner, for a
// moment. `start()`; fill the window with it.
Item {
  id: root

  property real shown: 0
  // Where the bands are, 0 to 1, going round as it rewinds.
  property real roll: 0
  visible: shown > 0
  opacity: shown

  function start() { rewindAnim.restart() }

  // A wash of the theme's colour, the picture going soft.
  Rectangle {
    anchors.fill: parent
    color: Util.alpha(Colors.accent, 0.06)
  }
  Repeater {
    model: 3
    Rectangle {
      readonly property real at: (root.roll * (1 + index * 0.37) + index / 3) % 1
      x: 0
      y: root.height * (1 - at) - height / 2
      width: root.width
      height: Style.space(10 + 14 * index)
      color: Util.alpha(Colors.foreground, 0.07 + 0.04 * index)
    }
  }
  Text {
    anchors { left: parent.left; top: parent.top; margins: Style.spacing.huge }
    text: "◀◀"
    color: Colors.foreground
    font.family: Style.font.family
    font.pixelSize: Style.font.displayLarge
    font.bold: true
    opacity: Math.round(root.roll * 8) % 2 === 0 ? 1 : 0.35
  }

  SequentialAnimation {
    id: rewindAnim
    NumberAnimation { target: root; property: "shown"; to: 1; duration: 120 }
    NumberAnimation { target: root; property: "roll"; from: 0; to: 3; duration: Style.ms(1400); easing.type: Easing.InOutSine }
    NumberAnimation { target: root; property: "shown"; to: 0; duration: 250 }
  }
}
