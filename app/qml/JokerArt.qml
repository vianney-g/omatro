import QtQuick
import omatro
import "Drawn.js" as Drawn

// A joker's drawing: the pixel art of art/jokers/<id>.txt, painted in
// the theme's colours (shaders/palette.frag), its pixels kept sharp; a
// boss's with `family: "bosses"` (art/bosses, square too); with
// `family: "oligarchy"`, `"commands"` or `"packs"`, an oligarchy card's, a
// command's or a pack's (art/oligarchy, art/commands, art/packs, 64 × 40:
// give it that shape). `ready` is false for one not drawn yet.
Item {
  id: root

  property string jokerId: ""
  property string family: "jokers"
  readonly property bool pixelDrawn: ((family === "jokers" ? Drawn.ids : Drawn[family]) || {})[jokerId] === true
  // Its vector drawing (VectorArt), while the vector style is on (V).
  readonly property bool vector: Style.vectorArt && vectorArt.drawn
  readonly property bool drawn: pixelDrawn || vectorArt.drawn
  readonly property bool ready: vector || (pixelDrawn && image.status === Image.Ready)

  implicitWidth: Style.space(112)
  implicitHeight: implicitWidth

  Image {
    id: image
    visible: false
    smooth: false
    source: root.pixelDrawn ? "../art/" + root.family + "/" + root.jokerId + ".pgm" : ""
  }
  ShaderEffect {
    anchors.fill: parent
    visible: root.ready && !root.vector
    property var source: image
    property color foreground: Colors.foreground
    property color accent: Colors.accent
    property color muted: Colors.muted
    property color background: Colors.background
    property color warm: Colors.warm
    property color urgent: Colors.urgent
    property color green: Colors.green
    property color cyan: Colors.cyan
    property color magenta: Colors.magenta
    property color orange: Colors.orange
    fragmentShader: "../shaders/palette.frag.qsb"
  }
  VectorArt {
    id: vectorArt
    anchors.fill: parent
    visible: root.vector
    family: root.family
    artId: root.jokerId
  }
}
