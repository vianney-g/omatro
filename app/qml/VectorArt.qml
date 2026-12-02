import QtQuick
import QtQuick.Shapes
import omatro
import "Vector.js" as Vector

// A vector drawing of art/vector/<family>/<id>.svg (build.rs turns it into
// Vector.js), drawn with Qt Quick Shapes in the theme's colours: the palette
// letters of the pixel art, worked out as shaders/palette.frag does. It
// fills the item, which should keep the drawing's shape (64 × 64 for a joker).
Item {
  id: root

  property string family: "jokers"
  property string artId: ""
  readonly property var art: Vector.art[family + "/" + artId]
  readonly property bool drawn: art !== undefined

  function mix(a, b, t) {
    return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, 1)
  }
  function luma(c) { return 0.299 * c.r + 0.587 * c.g + 0.114 * c.b }

  // How far a shade goes towards black (as palette.frag).
  readonly property real shade: 0.35
  readonly property bool darkTheme: luma(Colors.background) < luma(Colors.foreground)
  readonly property var colours: {
    var black = Qt.rgba(0, 0, 0, 1), white = Qt.rgba(1, 1, 1, 1)
    var darker = darkTheme ? Colors.background : Colors.foreground
    var lighter = darkTheme ? Colors.foreground : Colors.background
    return {
      k: Colors.foreground, a: Colors.accent, m: Colors.muted, b: Colors.background,
      w: Colors.warm, r: Colors.urgent, g: Colors.green, c: Colors.cyan,
      p: Colors.magenta, o: Colors.orange,
      d: mix(darker, black, 0.4), l: mix(lighter, white, 0.4),
      A: mix(Colors.accent, black, shade), W: mix(Colors.warm, black, shade),
      R: mix(Colors.urgent, black, shade), G: mix(Colors.green, black, shade),
      C: mix(Colors.cyan, black, shade), P: mix(Colors.magenta, black, shade),
      O: mix(Colors.orange, black, shade)
    }
  }
  function colour(letter) { return letter === "" ? "transparent" : colours[letter] }

  implicitWidth: Style.space(112)
  implicitHeight: art ? implicitWidth * art.h / art.w : implicitWidth

  Item {
    width: root.art ? root.art.w : 64
    height: root.art ? root.art.h : 64
    transformOrigin: Item.TopLeft
    scale: root.width / width

    Repeater {
      model: root.art ? root.art.shapes : []

      // [path, fill, stroke, width, cap, join, dash, evenodd]
      Shape {
        id: shape
        readonly property var s: modelData
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
          readonly property var s: shape.s
          fillColor: root.colour(s[1])
          fillRule: s[7] ? ShapePath.OddEvenFill : ShapePath.WindingFill
          strokeColor: root.colour(s[2])
          strokeWidth: s[2] === "" ? -1 : s[3]
          capStyle: s[4] === "round" ? ShapePath.RoundCap : s[4] === "square" ? ShapePath.SquareCap : ShapePath.FlatCap
          joinStyle: s[5] === "round" ? ShapePath.RoundJoin : s[5] === "bevel" ? ShapePath.BevelJoin : ShapePath.MiterJoin
          strokeStyle: s[6] === "" ? ShapePath.SolidLine : ShapePath.DashLine
          // Qt counts dashes in stroke widths, SVG in units.
          dashPattern: s[6] === "" ? [] : s[6].split(/[ ,]+/).map(function(v) { return Number(v) / s[3] })
          PathSvg { path: shape.s[0] }
        }
      }
    }
  }
}
