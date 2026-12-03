import QtQuick
import omatro

// A drawing (VectorArt, art/vector/<family>/<id>.svg), in the theme's
// colours: a joker's; a boss's with `family: "bosses"` (square too); with
// `family: "oligarchy"`, `"commands"`, `"packs"` or `"vouchers"`, an oligarchy
// card's, a command's, a pack's or a pull request pair's (64 × 40: give it
// that shape). `ready` is false for one not drawn yet.
Item {
  id: root

  property string jokerId: ""
  property string family: "jokers"
  readonly property bool drawn: vectorArt.drawn
  readonly property bool ready: drawn

  implicitWidth: Style.space(112)
  implicitHeight: implicitWidth

  VectorArt {
    id: vectorArt
    anchors.fill: parent
    family: root.family
    artId: root.jokerId
  }
}
