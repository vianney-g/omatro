import QtQuick
import omatro

// The whole screen glitching for a moment (a score that overflowed):
// `start()`. It draws `source` through glitch.frag, hiding the real one
// meanwhile; idle, it costs nothing. Fill the window with it, outside
// `source`.
Item {
  id: root

  property Item source: null
  property real amount: 0
  property real seed: 0
  visible: amount > 0

  function start() { glitchAnim.restart() }

  ShaderEffectSource {
    id: capture
    anchors.fill: parent
    sourceItem: root.visible ? root.source : null
    hideSource: root.visible
    live: true
    visible: false
  }
  ShaderEffect {
    anchors.fill: parent
    property variant source: capture
    property real amount: root.amount
    property real seed: root.seed
    fragmentShader: "../shaders/glitch.frag.qsb"
  }
  // New bands, frame after frame.
  Timer {
    interval: 50
    repeat: true
    running: root.visible
    onTriggered: root.seed = Math.random() * 100
  }

  SequentialAnimation {
    id: glitchAnim
    NumberAnimation { target: root; property: "amount"; to: 1; duration: 60 }
    PauseAnimation { duration: 250 }
    NumberAnimation { target: root; property: "amount"; to: 0.3; duration: 80 }
    PauseAnimation { duration: 80 }
    NumberAnimation { target: root; property: "amount"; to: 1; duration: 40 }
    PauseAnimation { duration: 120 }
    NumberAnimation { target: root; property: "amount"; to: 0; duration: 150 }
  }
}
