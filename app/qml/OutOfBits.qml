import QtQuick
import omatro

// The end of endless mode: the next ante's targets are past the largest
// number. The game is finished, told as a compiler error (rustc's layout:
// error, location, notes, help), line after line; then the way out: a new
// game, the seed to copy. The compiler's own words (error, note, help)
// stay in English, as on a real terminal.
Rectangle {
  id: root

  property var game: null
  signal newGame()

  function copySeed() { seed.copy() }

  color: Qt.rgba(0, 0, 0, 0.94)

  MouseArea { anchors.fill: parent }

  readonly property color text: "#c8c8c8"

  // The lines: a list of [text, colour, bold] pieces each.
  property var lines: []
  function build() {
    var ante = root.game ? root.game.ante : 39
    var plain = function(t) { return [t, root.text, false] }
    var gutter = function(t) { return [t, Colors.accent, true] }
    var keyword = function(t, c) { return [t, c, true] }
    root.lines = [
      [plain("$ omatro --endless")],
      [plain(" ")],
      [keyword("error[E1337]", Colors.urgent),
       keyword(": " + I18n.tr("ante {n} needs a score past the largest number", { n: ante }), Colors.foreground)],
      [gutter("  --> "), plain(I18n.tr("ante {n}, small blind", { n: ante }))],
      [gutter("   |")],
      [gutter("   = "), keyword("note", Colors.foreground), plain(": " + I18n.tr("target: inf"))],
      [gutter("   = "), keyword("note", Colors.foreground), plain(": " + I18n.tr("there is no number left to beat"))],
      [gutter("   = "), keyword("help", Colors.green), plain(": " + I18n.tr("you finished omatro"))],
    ]
    root.shown = 0
    typing.start()
  }

  // How many lines are out.
  property int shown: 0
  Timer {
    id: typing
    interval: 160
    repeat: true
    onTriggered: if (++root.shown >= root.lines.length) stop()
  }
  // Once `game` has the finished state too (it may follow `visible`).
  onVisibleChanged: if (visible) Qt.callLater(build); else typing.stop()

  Column {
    anchors { left: parent.left; right: parent.right; top: parent.top; margins: Style.spacing.huge }
    spacing: Style.spacing.xs

    Repeater {
      model: root.lines.slice(0, root.shown)
      Row {
        Repeater {
          model: modelData
          Text {
            text: modelData[0]
            color: modelData[1]
            font.family: Style.font.family
            font.pixelSize: Style.font.subtitle
            font.bold: modelData[2]
          }
        }
      }
    }
    // The cursor, blinking.
    Rectangle {
      width: Style.space(9); height: Style.font.subtitle
      color: root.text
      SequentialAnimation on opacity {
        running: root.visible
        loops: Animation.Infinite
        PropertyAction { value: 1 }
        PauseAnimation { duration: 500 }
        PropertyAction { value: 0 }
        PauseAnimation { duration: 500 }
      }
    }

    // The way out, once the error is written: in the theme's colours, as
    // its buttons are.
    Item { width: 1; height: Style.spacing.huge }
    Rectangle {
      width: wayOut.implicitWidth + 2 * Style.spacing.huge
      height: wayOut.implicitHeight + 2 * Style.spacing.xxl
      radius: Style.cornerRadius
      color: Colors.background
      border.width: Style.space(2)
      border.color: Colors.green
      opacity: root.shown >= root.lines.length ? 1 : 0
      Behavior on opacity { NumberAnimation { duration: 300 } }
      Row {
        id: wayOut
        anchors.centerIn: parent
        spacing: Style.spacing.xxl
        Button {
          text: I18n.tr("New game (Enter)")
          bordered: true
          onClicked: root.newGame()
        }
        SeedLabel {
          id: seed
          anchors.verticalCenter: parent.verticalCenter
          code: root.game ? root.game.seed_code : ""
          shortcut: "Ctrl+C"
          pixelSize: Style.font.caption
        }
      }
    }
  }
}
