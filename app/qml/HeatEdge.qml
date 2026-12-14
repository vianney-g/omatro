import QtQuick
import omatro

// Thermal throttling: the edges of the screen glow red-hot, pulsing a few
// times as they cool down. `start()`; fill the window with it.
Item {
  id: root

  property real heat: 0
  visible: heat > 0
  readonly property real depth: Style.space(90)
  readonly property color hot: Util.alpha(Colors.orange, 0.55 * heat)
  readonly property color cold: Util.alpha(Colors.orange, 0)

  function start() { heatAnim.restart() }

  Rectangle {
    anchors { left: parent.left; right: parent.right; top: parent.top }
    height: root.depth
    gradient: Gradient {
      GradientStop { position: 0; color: root.hot }
      GradientStop { position: 1; color: root.cold }
    }
  }
  Rectangle {
    anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
    height: root.depth
    gradient: Gradient {
      GradientStop { position: 0; color: root.cold }
      GradientStop { position: 1; color: root.hot }
    }
  }
  Rectangle {
    anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
    width: root.depth
    gradient: Gradient {
      orientation: Gradient.Horizontal
      GradientStop { position: 0; color: root.hot }
      GradientStop { position: 1; color: root.cold }
    }
  }
  Rectangle {
    anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
    width: root.depth
    gradient: Gradient {
      orientation: Gradient.Horizontal
      GradientStop { position: 0; color: root.cold }
      GradientStop { position: 1; color: root.hot }
    }
  }

  SequentialAnimation {
    id: heatAnim
    NumberAnimation { target: root; property: "heat"; to: 1; duration: 250; easing.type: Easing.OutQuad }
    SequentialAnimation {
      loops: 3
      NumberAnimation { target: root; property: "heat"; to: 0.55; duration: 350; easing.type: Easing.InOutSine }
      NumberAnimation { target: root; property: "heat"; to: 1; duration: 350; easing.type: Easing.InOutSine }
    }
    NumberAnimation { target: root; property: "heat"; to: 0; duration: 700; easing.type: Easing.InQuad }
  }
}
