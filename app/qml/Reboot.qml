import QtQuick
import omatro

// A hand at 1000× the blind: the game panics, of joy. The screen goes to
// the console, the boot lines come out one by one, Omarchy's logo shows,
// and the game comes back. `start()`; a click or a key (`skip()`) ends it
// early; `done()` once the game shows again. Sober effects fade it in.
Rectangle {
  id: root

  signal done()

  color: "black"
  opacity: 0
  visible: opacity > 0

  readonly property color text: "#c8c8c8"
  // [status, text]: "OK", "FAILED" or "" (a line of its own).
  property var lines: []
  property int shown: 0

  function start() {
    lines = [
      ["OK", I18n.tr("Started Score Overflow Daemon.")],
      ["OK", I18n.tr("Reached target: Way Too Many Points.")],
      ["FAILED", I18n.tr("Failed to start Modesty Service.")],
      ["", I18n.tr("Rebooting into the next hand…")],
    ]
    shown = 0
    logo.opacity = 0
    finish.stop()
    boot.restart()
  }
  function skip() {
    if (!visible || finish.running) return
    boot.stop()
    finish.restart()
  }

  MouseArea {
    anchors.fill: parent
    onClicked: root.skip()
  }

  Column {
    anchors { left: parent.left; top: parent.top; margins: Style.spacing.huge }
    spacing: Style.spacing.sm
    Repeater {
      model: root.shown
      Row {
        readonly property var line: root.lines[index]
        Text {
          // "[  OK  ] ", "[FAILED] ", or as wide, blank.
          text: line[0] === "" ? "         " : "["
          color: root.text
          font.family: Style.font.family
          font.pixelSize: Style.font.subtitle
        }
        Text {
          visible: line[0] !== ""
          text: line[0] === "OK" ? "  OK  " : line[0]
          color: line[0] === "OK" ? Colors.green : Colors.urgent
          font.family: Style.font.family
          font.pixelSize: Style.font.subtitle
          font.bold: true
        }
        Text {
          text: (line[0] === "" ? "" : "] ") + line[1]
          color: root.text
          font.family: Style.font.family
          font.pixelSize: Style.font.subtitle
        }
      }
    }
  }

  OmarchyLogo {
    id: logo
    anchors.centerIn: parent
    width: Style.space(220)
    color: Colors.accent
    opacity: 0
  }

  SequentialAnimation {
    id: boot
    NumberAnimation { target: root; property: "opacity"; to: 1; duration: Style.sober ? 300 : 40 }
    PauseAnimation { duration: 250 }
    ScriptAction { script: root.shown = 1 }
    PauseAnimation { duration: 350 }
    ScriptAction { script: root.shown = 2 }
    PauseAnimation { duration: 350 }
    ScriptAction { script: root.shown = 3 }
    PauseAnimation { duration: 450 }
    ScriptAction { script: root.shown = 4 }
    PauseAnimation { duration: 400 }
    NumberAnimation { target: logo; property: "opacity"; to: 1; duration: 300 }
    PauseAnimation { duration: 600 }
    ScriptAction { script: finish.restart() }
  }
  SequentialAnimation {
    id: finish
    NumberAnimation { target: root; property: "opacity"; to: 0; duration: 400; easing.type: Easing.InQuad }
    ScriptAction { script: root.done() }
  }
}
