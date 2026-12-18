import QtQuick
import QtQuick.Shapes
import omatro
import "Labels.js" as Labels

// A joker: rarity, name, effect, what it adds now, its quip and its edition.
// Compact, a drawn joker shows its drawing and name instead, with what it
// adds now (badge, what it copies), its stickers and edition: its text is
// read in its full view, hovered, beside it (`peek`, through Peek and
// CardPeek; the joker row shows it under the row itself).
// Hovered, it leans towards the pointer in perspective, a light following
// the pointer on it; at rest, it keeps still.
Item {
  id: root

  property var joker: null
  // Its drawing rather than its text, when it has one (JokerArt).
  property bool compact: false
  readonly property bool showArt: compact && art.ready
  // Drawn, hovered: its full view beside it.
  property bool peek: true
  // The Kernel Panic: jokers face down.
  property bool hidden: false
  // Hovered, its terms are explained beside it (Glossary).
  // Its stickers are explained too. Narrowed, its full-size view explains
  // them instead (CardPeek).
  property bool hints: true
  HoverHandler {
    id: hover
    onHoveredChanged: if (root.showArt && root.peek) {
        if (hovered && !root.hidden) Peek.showJoker(root, root.joker, null, false)
        else Peek.hide(root)
      } else if (root.hints) hovered && !root.hidden ? Hints.show(root, root.joker ? root.joker.description
      + root.stickers.map(function(s) { return " " + s.name }).join("") : "", root.joker ? root.joker.name : "") : Hints.hide(root)
  }
  Component.onDestruction: Peek.hide(root)

  // Welded, Worn, Leased (the higher difficulty levels).
  readonly property var stickers: joker && joker.stickers ? joker.stickers : []
  // A Worn joker past its blinds does nothing.
  readonly property bool wornOut: stickers.some(function(s) { return s.id === "worn" && s.blinds_left === 0 })

  // The edition moves (off where many jokers show at once).
  property bool lively: true

  // The Windows Update: this joker does nothing this hand.
  property bool disabled: false
  // What a growing joker gives right now: {kind, text}.
  property var bonus: joker ? joker.bonus : null

  width: Style.space(120)
  height: Style.space(230)

  readonly property var edition: joker ? joker.edition : null
  readonly property color rarityColor: !joker ? Colors.muted
    : joker.rarity === "extra" ? Colors.accent
    : joker.rarity === "core" ? Colors.muted : Colors.urgent

  // Leaning towards the pointer: from -1 to 1 across the joker, 0 at rest.
  readonly property real leanX: hover.hovered ? Math.max(-1, Math.min(1, (hover.point.position.x - width / 2) / (width / 2))) : 0
  readonly property real leanY: hover.hovered ? Math.max(-1, Math.min(1, (hover.point.position.y - height / 2) / (height / 2))) : 0
  transform: [
    Rotation {
      origin.x: root.width / 2; origin.y: root.height / 2
      axis { x: 0; y: 1; z: 0 }
      angle: 14 * root.leanX
      Behavior on angle { NumberAnimation { duration: 120; easing.type: Easing.OutQuad } }
    },
    Rotation {
      origin.x: root.width / 2; origin.y: root.height / 2
      axis { x: 1; y: 0; z: 0 }
      angle: -10 * root.leanY
      Behavior on angle { NumberAnimation { duration: 120; easing.type: Easing.OutQuad } }
    },
    // Its own motion as it acts (react), when the card is what acts:
    // squashed from its foot, swung from its top, moved.
    Scale {
      id: squash; origin.x: root.width / 2; origin.y: root.height
      xScale: root.drawnActs ? 1 : body.xScale; yScale: root.drawnActs ? 1 : body.yScale
    },
    Rotation { id: swing; origin.x: root.width / 2; origin.y: 0; angle: root.drawnActs ? 0 : body.swing },
    Translate { id: kick; x: root.drawnActs ? 0 : body.x; y: root.drawnActs ? 0 : body.y }
  ]

  // How it moves as it acts: the motions animate it, and it applies to
  // the card, or to its drawing alone when the joker escapes its card
  // (drawnActs).
  QtObject {
    id: body
    property real x: 0
    property real y: 0
    property real rotation: 0
    property real scale: 1
    property real xScale: 1
    property real yScale: 1
    // From its top, like a pendulum.
    property real swing: 0
    // Turned over, around its vertical axis.
    property real turn: 0
    // Flickering (Segfault) or gone for an instant (ThePrimeagen).
    property real blink: 1
  }
  // The drawing acts rather than the card: a joker that stands for a thing
  // or a character (Main.personalities' `escapes`), drawn.
  property bool drawnActs: false

  function flash(text, color) {
    drawnActs = false
    popup.text = text
    popup.color = color
    flashAnim.restart()
  }
  // The joker acts its own way, after its personality (Main.jokerAct):
  // `motion` names one of `motions`. Sober effects, or a motion it doesn't
  // know, give the plain flash.
  function react(motion, text, color, escapes) {
    var anim = motions[motion]
    if (Style.sober || !anim) return flash(text, color)
    flashAnim.stop()
    rest()
    drawnActs = !!escapes && showArt && !hidden
    // Drawn, Hype Cycle's balloon soars higher.
    if (motion === "hype" && drawnActs) anim = balloonAnim
    popup.text = text
    popup.color = color
    popupAnim.punch = motion === "recoil" ? 1.8 : 1.25
    popupAnim.restart()
    anim.restart()
  }
  readonly property var motions: ({
    recoil: recoilAnim, glitch: glitchAnim, squeak: squeakAnim, heartbeat: heartbeatAnim,
    alarm: alarmAnim, nod: nodAnim, vibrate: vibrateAnim, stamp: stampAnim,
    bisect: bisectAnim, spin: spinAnim, proud: proudAnim, jitter: jitterAnim,
    pendulum: pendulumAnim, dash: dashAnim, depart: departAnim, snapshot: snapshotAnim,
    zap: zapAnim, drain: drainAnim, vanish: vanishAnim, offby: offbyAnim,
    recurse: recurseAnim, collide: collideAnim, split: splitAnim, lightsOut: lightsOutAnim,
    tile: tileAnim, press: pressAnim, fizz: fizzAnim, hype: hypeAnim, flip: flipAnim,
  })
  // Back at rest, before a motion starts (one may cut another short).
  function rest() {
    body.x = 0
    body.y = 0
    body.rotation = 0
    body.scale = 1
    body.xScale = 1
    body.yScale = 1
    body.swing = 0
    body.turn = 0
    body.blink = 1
    shutter.opacity = 0
    ghost.opacity = 0
    wagons.opacity = 0
    dimmer.opacity = 0
    gauge.opacity = 0
    gauge.progress = false
    wiper.height = 0
    halves.visible = false
    halves.spread = 0
    halves.tilt = 0
    halves.drop = 0
    halves.opacity = 1
  }
  // Release Train out of the row, or one leaving it, over the other jokers
  // (CardRow's delegate raises it).
  readonly property bool travelling: departAnim.running || leaving

  // Leaving the row (Main.jokerExit): it plays its way out, `how` naming one
  // of `exits`, saying `text` meanwhile, then stays gone until the row is
  // built again from the next state. Eaten, it goes into `toward`.
  property bool leaving: false
  property bool gone: false
  opacity: gone ? 0 : 1
  property real exitDx: 0
  readonly property var exits: ({
    fall: fallAnim, shatter: shatterAnim, eaten: eatenAnim, wipe: wipeAnim, restore: restoreAnim,
  })
  function leave(how, text, color, toward) {
    flashAnim.stop()
    popupAnim.stop()
    rest()
    drawnActs = false
    leaving = true
    exitDx = toward ? toward.mapToItem(root, toward.width / 2, 0).x - root.width / 2 : 0
    popup.text = text || ""
    popup.color = color || Colors.urgent
    popup.opacity = 0
    if (text) exitTextAnim.restart()
    exits[how].restart()
  }

  // The edition's shadow, under the joker (EditionLayer).
  EditionLayer {
    anchors.fill: parent
    scale: face.scale
    rotation: face.rotation
    behind: true
    visible: !root.hidden
    kind: root.edition ? root.edition.id : ""
  }

  Rectangle {
    id: face
    anchors.fill: parent
    rotation: root.drawnActs ? 0 : body.rotation
    scale: root.drawnActs ? 1 : body.scale
    // Bit Twiddling turns it over (what it says doesn't turn).
    transform: Rotation {
      origin.x: root.width / 2; origin.y: root.height / 2; axis { x: 0; y: 1; z: 0 }
      angle: root.drawnActs ? 0 : body.turn
    }
    radius: Style.cornerRadius
    color: Qt.tint(Colors.background, Util.alpha(Colors.accent, root.edition ? 0.20 : 0.10))
    border.width: root.edition ? Style.space(2) : Style.normalBorderWidth
    // Compact, the border tells the rarity, which is not written.
    border.color: root.edition ? Colors.accent
      : root.showArt ? Util.alpha(root.rarityColor, 0.8)
      : Util.alpha(Colors.accent, Style.normalBorderAlpha)
    opacity: ((root.disabled || root.wornOut) && !root.hidden ? 0.4 : 1) * (root.drawnActs ? 1 : body.blink)

    // The edition, under the joker's text.
    EditionLayer {
      anchors.fill: parent
      visible: !root.hidden
      lively: root.lively
      kind: root.edition ? root.edition.id : ""
    }

    Column {
      id: content
      anchors { left: parent.left; right: parent.right; top: parent.top; margins: Style.space(8) }
      // Compact, the drawing in the middle of the card.
      anchors.topMargin: root.showArt ? Math.max(Style.space(8), (face.height - implicitHeight) / 2 - Style.space(12)) : Style.space(8)
      spacing: root.showArt ? Style.space(8) : Style.space(4)

      Text {
        width: parent.width
        visible: !root.showArt
        horizontalAlignment: Text.AlignHCenter
        text: root.joker ? I18n.tr(root.joker.rarity_name) : ""
        color: root.rarityColor
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
      }
      Text {
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        text: root.joker ? root.joker.name : ""
        color: Colors.accent
        font.family: Style.font.family
        font.pixelSize: Style.font.subtitle
        font.bold: true
      }
      JokerArt {
        id: art
        anchors.horizontalCenter: parent.horizontalCenter
        // Escaping its card as it acts (drawnActs), the same motions as the
        // card's, around its own centre and foot.
        readonly property bool acts: root.drawnActs
        rotation: acts ? body.rotation : 0
        scale: acts ? body.scale : 1
        opacity: acts ? body.blink : 1
        transform: [
          Rotation {
            origin.x: art.width / 2; origin.y: art.height / 2; axis { x: 0; y: 1; z: 0 }
            angle: art.acts ? body.turn : 0
          },
          Scale {
            origin.x: art.width / 2; origin.y: art.height
            xScale: art.acts ? body.xScale : 1; yScale: art.acts ? body.yScale : 1
          },
          Rotation { origin.x: art.width / 2; origin.y: 0; angle: art.acts ? body.swing : 0 },
          Translate { x: art.acts ? body.x : 0; y: art.acts ? body.y : 0 }
        ]
        visible: root.showArt
        jokerId: root.joker ? root.joker.id : ""
      }
      Text {
        width: parent.width
        visible: !root.showArt
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        textFormat: Text.StyledText
        text: root.joker ? Labels.highlight(root.joker.description, Hints.terms, root.joker.name) : ""
        color: Colors.foreground
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
      }
      // Fork, Upstream: what it copies.
      Text {
        width: parent.width
        visible: text !== ""
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        text: root.joker && root.joker.current ? root.joker.current : ""
        color: Colors.accent
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
        font.bold: true
      }
      // Badge: the bonus a growing joker gives right now; pulses when it changes.
      Rectangle {
        id: badge
        anchors.horizontalCenter: parent.horizontalCenter
        visible: root.bonus !== null && root.bonus !== undefined
        readonly property color tint: !visible ? Colors.accent
          : root.bonus.kind === "mult" || root.bonus.kind === "x_mult" ? Colors.urgent : Colors.accent
        width: badgeText.implicitWidth + 2 * Style.space(8)
        height: badgeText.implicitHeight + 2 * Style.space(3)
        radius: height / 2
        color: Util.alpha(tint, 0.18)
        border.width: Style.normalBorderWidth
        border.color: tint
        Text {
          id: badgeText
          anchors.centerIn: parent
          text: badge.visible ? root.bonus.text : ""
          color: badge.tint
          font.family: Style.font.family
          font.pixelSize: Style.font.body
          font.bold: true
          onTextChanged: if (badge.visible) pulse.restart()
        }
        SequentialAnimation {
          id: pulse
          NumberAnimation { target: badge; property: "scale"; to: 1.25; duration: 120 }
          NumberAnimation { target: badge; property: "scale"; to: 1; duration: 220; easing.type: Easing.OutBack }
        }
      }
      Text {
        width: parent.width
        visible: !root.showArt
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        text: root.joker ? root.joker.quip : ""
        color: Colors.muted
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
        font.italic: true
      }
    }

    // Stickers, above the edition.
    Flow {
      anchors { left: parent.left; right: parent.right; bottom: editionText.visible ? editionText.top : parent.bottom; margins: Style.space(6) }
      spacing: Style.space(3)
      Repeater {
        model: root.stickers
        Rectangle {
          readonly property color tint: modelData.id === "welded" ? Colors.accent : Colors.urgent
          width: stickerText.implicitWidth + 2 * Style.space(5)
          height: stickerText.implicitHeight + 2 * Style.space(2)
          radius: Style.cornerRadius
          color: Util.alpha(tint, 0.18)
          border.width: Style.normalBorderWidth
          border.color: tint
          Text {
            id: stickerText
            anchors.centerIn: parent
            text: modelData.name + (modelData.blinds_left !== null ? " · " + modelData.blinds_left : "")
            color: parent.tint
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
            font.bold: true
          }
        }
      }
    }

    // Edition, at the bottom.
    Text {
      id: editionText
      anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: Style.space(6) }
      visible: root.edition !== null
      horizontalAlignment: Text.AlignHCenter
      wrapMode: Text.WordWrap
      // Compact, its name alone: its effect is in the full view.
      text: !root.edition ? "" : root.showArt ? root.edition.name
        : root.edition.name + " · " + root.edition.description
      color: Colors.accent
      font.family: Style.font.family
      font.pixelSize: Style.font.caption
      font.bold: true
    }

    // The light on it, following the pointer.
    Shape {
      anchors.fill: parent
      visible: hover.hovered && !root.hidden
      opacity: 0.5
      ShapePath {
        strokeWidth: -1
        fillGradient: RadialGradient {
          centerX: hover.point.position.x; centerY: hover.point.position.y
          focalX: centerX; focalY: centerY
          centerRadius: root.width * 0.9
          focalRadius: 0
          GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 0.3) }
          GradientStop { position: 1; color: "transparent" }
        }
        PathRectangle { x: 0; y: 0; width: root.width; height: root.height; radius: Style.cornerRadius }
      }
    }

    // The Kernel Panic: face down.
    Rectangle {
      anchors.fill: parent
      visible: root.hidden
      radius: Style.cornerRadius
      color: Qt.tint(Colors.background, Util.alpha(Colors.urgent, 0.25))
      border.width: Style.space(2)
      border.color: Util.alpha(Colors.urgent, 0.6)
      Text {
        anchors.centerIn: parent
        text: "?"
        color: Colors.urgent
        font.family: Style.font.family
        font.pixelSize: Style.font.displayLarge
        font.bold: true
      }
    }

    // Low Battery: the screen dims to save power, its gauge empty.
    Rectangle {
      id: dimmer
      anchors.fill: parent
      radius: Style.cornerRadius
      color: "black"
      opacity: 0
      visible: opacity > 0
    }
    Item {
      id: gauge
      property real level: 1
      // Distro Hopping's formatting: a progress bar rather than a charge.
      property bool progress: false
      anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: Style.space(16) }
      width: parent.width * 0.62
      height: Style.space(18)
      z: 1
      opacity: 0
      visible: opacity > 0
      Rectangle {
        id: gaugeBody
        width: parent.width - Style.space(5)
        height: parent.height
        radius: Style.space(3)
        color: "transparent"
        border.width: Style.space(2)
        border.color: Colors.foreground
        Rectangle {
          id: gaugeFill
          x: Style.space(4); y: Style.space(4)
          height: parent.height - Style.space(8)
          width: Math.max(Style.space(2), (parent.width - Style.space(8)) * gauge.level)
          radius: Style.space(1)
          color: gauge.progress || gauge.level > 0.2 ? Colors.accent : Colors.urgent
        }
      }
      Rectangle {
        anchors { left: gaugeBody.right; verticalCenter: parent.verticalCenter }
        width: Style.space(4)
        height: parent.height * 0.45
        color: Colors.foreground
      }
    }

    // Distro Hopping formats it: wiped blank from the top, the gauge over it.
    Rectangle {
      id: wiper
      width: parent.width
      height: 0
      radius: Style.cornerRadius
      color: face.color
      border.width: face.border.width
      border.color: face.border.color
      visible: height > 0
    }

    // Profile Picture's camera flash.
    Rectangle {
      id: shutter
      anchors.fill: parent
      radius: Style.cornerRadius
      color: "white"
      opacity: 0
      visible: opacity > 0
    }
  }

  // Hash Collision's double, hitting it.
  ShaderEffectSource {
    id: ghost
    width: root.width
    height: root.height
    sourceItem: face
    opacity: 0
    visible: opacity > 0
    live: visible
  }

  // Split Brain's two halves, each going its own way (what splits is
  // hidden meanwhile): the card, or its drawing when that acts.
  Item {
    id: halves
    visible: false
    property Item source: face
    property real spread: 0
    property real tilt: 0
    // Stable Release's pieces, falling.
    property real drop: 0
    // Over what splits, at its place.
    function cover(item) {
      source = item
      var p = item.mapToItem(root, 0, 0)
      x = p.x
      y = p.y
      width = item.width
      height = item.height
      visible = true
    }
    ShaderEffectSource {
      x: -halves.spread
      y: halves.drop
      width: halves.width / 2
      height: halves.height
      rotation: -halves.tilt
      sourceItem: halves.source
      sourceRect: Qt.rect(0, 0, halves.width / 2, halves.height)
      hideSource: halves.visible
      live: halves.visible
    }
    ShaderEffectSource {
      x: halves.width / 2 + halves.spread
      y: halves.drop * 0.8
      width: halves.width / 2
      height: halves.height
      rotation: halves.tilt
      sourceItem: halves.source
      sourceRect: Qt.rect(halves.width / 2, 0, halves.width / 2, halves.height)
      live: halves.visible
    }
  }

  // Release Train's wagons, behind it as it leaves.
  Item {
    id: wagons
    opacity: 0
    visible: opacity > 0
    Repeater {
      model: 2
      ShaderEffectSource {
        x: -(index + 1) * (root.width + Style.space(10))
        width: root.width
        height: root.height
        sourceItem: face
        live: wagons.visible
        opacity: 0.55 - 0.2 * index
      }
    }
  }

  // The Windows Update: disabled this hand.
  Text {
    anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: Style.space(40) }
    visible: (root.disabled || root.wornOut) && !root.hidden
    text: I18n.tr(root.wornOut ? "worn out" : "disabled")
    color: Colors.urgent
    font.family: Style.font.family
    font.pixelSize: Style.font.subtitle
    font.bold: true
  }

  Text {
    id: popup
    anchors { horizontalCenter: parent.horizontalCenter; top: parent.bottom; topMargin: Style.space(6) }
    // Release Train leaves, or it leaves the row: what it says stays.
    transform: Translate { x: root.travelling ? -kick.x : 0; y: root.leaving ? -kick.y : 0 }
    opacity: 0
    horizontalAlignment: Text.AlignHCenter
    font.family: Style.font.family
    font.pixelSize: Style.font.heading
    font.bold: true
  }

  SequentialAnimation {
    id: flashAnim
    ParallelAnimation {
      NumberAnimation { target: body; property: "scale"; from: 1; to: 1.1; duration: Style.ms(90) }
      NumberAnimation { target: body; property: "rotation"; from: 0; to: -4; duration: Style.ms(90) }
      NumberAnimation { target: popup; property: "opacity"; to: 1; duration: Style.ms(90) }
    }
    ParallelAnimation {
      NumberAnimation { target: body; property: "scale"; to: 1; duration: Style.ms(180); easing.type: Easing.OutBack }
      NumberAnimation { target: body; property: "rotation"; to: 0; duration: Style.ms(180); easing.type: Easing.OutBack }
    }
    PauseAnimation { duration: Style.ms(220) }
    NumberAnimation { target: popup; property: "opacity"; to: 0; duration: Style.ms(200) }
  }

  // What a joker says as it acts its own way, punched out under it.
  SequentialAnimation {
    id: popupAnim
    property real punch: 1.25
    ParallelAnimation {
      NumberAnimation { target: popup; property: "opacity"; to: 1; duration: Style.ms(30) }
      NumberAnimation { target: popup; property: "scale"; from: popupAnim.punch; to: 1; duration: Style.ms(160); easing.type: Easing.OutBack }
    }
    PauseAnimation { duration: Style.ms(330) }
    NumberAnimation { target: popup; property: "opacity"; to: 0; duration: Style.ms(200) }
  }

  // The motions, each short enough (about 400 ms) for a joker that acts
  // at every card.

  // Bang Bang fires: it kicks up and back, then settles.
  SequentialAnimation {
    id: recoilAnim
    ScriptAction { script: root.rest() }
    ParallelAnimation {
      NumberAnimation { target: body; property: "rotation"; to: -14; duration: Style.ms(50); easing.type: Easing.OutQuad }
      NumberAnimation { target: body; property: "y"; to: -Style.space(18); duration: Style.ms(50); easing.type: Easing.OutQuad }
      NumberAnimation { target: body; property: "scale"; to: 1.12; duration: Style.ms(50) }
    }
    ParallelAnimation {
      NumberAnimation { target: body; property: "rotation"; to: 0; duration: Style.ms(320); easing.type: Easing.OutBack }
      NumberAnimation { target: body; property: "y"; to: 0; duration: Style.ms(320); easing.type: Easing.OutBounce }
      NumberAnimation { target: body; property: "scale"; to: 1; duration: Style.ms(320); easing.type: Easing.OutBack }
    }
  }

  // Segfault: digital glitch, jumping from place to place, flickering.
  SequentialAnimation {
    id: glitchAnim
    ScriptAction { script: root.rest() }
    SequentialAnimation {
      loops: 7
      ScriptAction {
        script: {
          body.x = (Math.random() - 0.5) * Style.space(24)
          body.y = (Math.random() - 0.5) * Style.space(8)
          body.blink = Math.random() < 0.3 ? 0.4 : 1
        }
      }
      PauseAnimation { duration: Style.ms(40) }
    }
    ScriptAction { script: root.rest() }
  }

  // Rubber Duck: squeezed, then springing back.
  SequentialAnimation {
    id: squeakAnim
    ScriptAction { script: root.rest() }
    ParallelAnimation {
      NumberAnimation { target: body; property: "xScale"; to: 1.22; duration: Style.ms(70); easing.type: Easing.OutQuad }
      NumberAnimation { target: body; property: "yScale"; to: 0.78; duration: Style.ms(70); easing.type: Easing.OutQuad }
    }
    ParallelAnimation {
      NumberAnimation { target: body; property: "xScale"; to: 1; duration: Style.ms(330); easing.type: Easing.OutElastic }
      NumberAnimation { target: body; property: "yScale"; to: 1; duration: Style.ms(330); easing.type: Easing.OutElastic }
    }
  }

  // Heartbleed: boom-boom.
  SequentialAnimation {
    id: heartbeatAnim
    ScriptAction { script: root.rest() }
    NumberAnimation { target: body; property: "scale"; to: 1.08; duration: Style.ms(60); easing.type: Easing.OutQuad }
    NumberAnimation { target: body; property: "scale"; to: 1; duration: Style.ms(90); easing.type: Easing.InQuad }
    NumberAnimation { target: body; property: "scale"; to: 1.15; duration: Style.ms(60); easing.type: Easing.OutQuad }
    NumberAnimation { target: body; property: "scale"; to: 1; duration: Style.ms(180); easing.type: Easing.InQuad }
  }

  // Friday Deploy: the pager rattles.
  SequentialAnimation {
    id: alarmAnim
    ScriptAction { script: root.rest() }
    SequentialAnimation {
      loops: 5
      NumberAnimation { target: body; property: "rotation"; to: 6; duration: Style.ms(30) }
      NumberAnimation { target: body; property: "rotation"; to: -6; duration: Style.ms(30) }
    }
    NumberAnimation { target: body; property: "rotation"; to: 0; duration: Style.ms(40) }
  }

  // Stable Release: a calm nod. Nothing more; that is the point.
  SequentialAnimation {
    id: nodAnim
    ScriptAction { script: root.rest() }
    NumberAnimation { target: body; property: "y"; to: Style.space(4); duration: Style.ms(180); easing.type: Easing.InOutSine }
    NumberAnimation { target: body; property: "y"; to: 0; duration: Style.ms(220); easing.type: Easing.InOutSine }
  }

  // Quad Core: every core busy, it hums.
  SequentialAnimation {
    id: vibrateAnim
    ScriptAction { script: root.rest() }
    SequentialAnimation {
      loops: 9
      NumberAnimation { target: body; property: "x"; to: Style.space(2); duration: Style.ms(20) }
      NumberAnimation { target: body; property: "x"; to: -Style.space(2); duration: Style.ms(20) }
    }
    NumberAnimation { target: body; property: "x"; to: 0; duration: Style.ms(20) }
  }

  // Code Review: stamped.
  SequentialAnimation {
    id: stampAnim
    ScriptAction { script: root.rest() }
    NumberAnimation { target: body; property: "scale"; to: 1.25; duration: Style.ms(110); easing.type: Easing.OutQuad }
    NumberAnimation { target: body; property: "scale"; to: 0.92; duration: Style.ms(50); easing.type: Easing.InQuad }
    NumberAnimation { target: body; property: "scale"; to: 1; duration: Style.ms(160); easing.type: Easing.OutBack }
  }

  // Git Bisect: left, right, ever closer to the bad commit.
  SequentialAnimation {
    id: bisectAnim
    ScriptAction { script: root.rest() }
    NumberAnimation { target: body; property: "x"; to: -Style.space(16); duration: Style.ms(70); easing.type: Easing.OutQuad }
    NumberAnimation { target: body; property: "x"; to: Style.space(8); duration: Style.ms(70); easing.type: Easing.InOutQuad }
    NumberAnimation { target: body; property: "x"; to: -Style.space(4); duration: Style.ms(70); easing.type: Easing.InOutQuad }
    NumberAnimation { target: body; property: "x"; to: Style.space(2); duration: Style.ms(70); easing.type: Easing.InOutQuad }
    NumberAnimation { target: body; property: "x"; to: 0; duration: Style.ms(70); easing.type: Easing.InQuad }
  }

  // Integer Overflow: past the maximum, round it goes.
  SequentialAnimation {
    id: spinAnim
    ScriptAction { script: root.rest() }
    NumberAnimation { target: body; property: "rotation"; from: 0; to: 360; duration: Style.ms(380); easing.type: Easing.InOutCubic }
    ScriptAction { script: body.rotation = 0 }
  }

  // DHH: stands tall, then leans in, sure of it.
  SequentialAnimation {
    id: proudAnim
    ScriptAction { script: root.rest() }
    ParallelAnimation {
      NumberAnimation { target: body; property: "y"; to: -Style.space(10); duration: Style.ms(130); easing.type: Easing.OutQuad }
      NumberAnimation { target: body; property: "scale"; to: 1.1; duration: Style.ms(130); easing.type: Easing.OutQuad }
    }
    NumberAnimation { target: body; property: "rotation"; to: 7; duration: Style.ms(100); easing.type: Easing.OutQuad }
    ParallelAnimation {
      NumberAnimation { target: body; property: "y"; to: 0; duration: Style.ms(180); easing.type: Easing.InOutQuad }
      NumberAnimation { target: body; property: "scale"; to: 1; duration: Style.ms(180); easing.type: Easing.InOutQuad }
      NumberAnimation { target: body; property: "rotation"; to: 0; duration: Style.ms(180); easing.type: Easing.InOutQuad }
    }
  }

  // Espresso Shot: too much coffee.
  SequentialAnimation {
    id: jitterAnim
    ScriptAction { script: root.rest() }
    SequentialAnimation {
      loops: 10
      ScriptAction {
        script: {
          body.x = (Math.random() - 0.5) * Style.space(8)
          body.y = (Math.random() - 0.5) * Style.space(8)
          body.rotation = (Math.random() - 0.5) * 6
        }
      }
      PauseAnimation { duration: Style.ms(30) }
    }
    ScriptAction { script: root.rest() }
  }

  // Cron Job: the clock's pendulum.
  SequentialAnimation {
    id: pendulumAnim
    ScriptAction { script: root.rest() }
    NumberAnimation { target: body; property: "swing"; to: 8; duration: Style.ms(90); easing.type: Easing.OutSine }
    NumberAnimation { target: body; property: "swing"; to: -6; duration: Style.ms(130); easing.type: Easing.InOutSine }
    NumberAnimation { target: body; property: "swing"; to: 3; duration: Style.ms(110); easing.type: Easing.InOutSine }
    NumberAnimation { target: body; property: "swing"; to: 0; duration: Style.ms(90); easing.type: Easing.InSine }
  }

  // ThePrimeagen: gone and back before you saw it. Blazingly fast.
  SequentialAnimation {
    id: dashAnim
    ScriptAction { script: root.rest() }
    ParallelAnimation {
      NumberAnimation { target: body; property: "x"; to: Style.space(60); duration: Style.ms(60); easing.type: Easing.InQuad }
      NumberAnimation { target: body; property: "blink"; to: 0; duration: Style.ms(60) }
    }
    ScriptAction { script: body.x = -Style.space(60) }
    ParallelAnimation {
      NumberAnimation { target: body; property: "x"; to: 0; duration: Style.ms(160); easing.type: Easing.OutBack }
      NumberAnimation { target: body; property: "blink"; to: 1; duration: Style.ms(100) }
    }
  }

  // Release Train: puffs and chugs, leaves by the right of the window,
  // its wagons behind, and comes back by the left, braking into place.
  // Where the window's edges are, in its own coordinates (at rest).
  function edge(right) {
    var w = root.Window.window ? root.Window.width : 2000
    return root.mapFromItem(null, right ? w : 0, 0).x
  }
  SequentialAnimation {
    id: departAnim
    ScriptAction { script: root.rest() }
    SequentialAnimation {
      loops: 2
      ParallelAnimation {
        NumberAnimation { target: body; property: "y"; to: -Style.space(5); duration: Style.ms(70); easing.type: Easing.OutQuad }
        NumberAnimation { target: body; property: "rotation"; to: -3; duration: Style.ms(70) }
      }
      ParallelAnimation {
        NumberAnimation { target: body; property: "y"; to: 0; duration: Style.ms(70); easing.type: Easing.InQuad }
        NumberAnimation { target: body; property: "rotation"; to: 0; duration: Style.ms(70) }
      }
    }
    ParallelAnimation {
      NumberAnimation { target: body; property: "x"; from: 0; to: root.edge(true) + 3 * root.width; duration: Style.ms(300); easing.type: Easing.InQuad }
      NumberAnimation { target: wagons; property: "opacity"; to: 1; duration: Style.ms(80) }
    }
    ScriptAction { script: body.x = root.edge(false) - root.width }
    ParallelAnimation {
      NumberAnimation { target: body; property: "x"; to: 0; duration: Style.ms(340); easing.type: Easing.OutBack; easing.overshoot: 1.2 }
      NumberAnimation { target: wagons; property: "opacity"; to: 0; duration: Style.ms(300); easing.type: Easing.InQuad }
    }
  }

  // Profile Picture: the camera flashes.
  SequentialAnimation {
    id: snapshotAnim
    ScriptAction { script: root.rest() }
    ParallelAnimation {
      NumberAnimation { target: shutter; property: "opacity"; to: 0.85; duration: Style.ms(30) }
      NumberAnimation { target: body; property: "scale"; to: 1.06; duration: Style.ms(30) }
    }
    ParallelAnimation {
      NumberAnimation { target: shutter; property: "opacity"; to: 0; duration: Style.ms(300); easing.type: Easing.OutQuad }
      NumberAnimation { target: body; property: "scale"; to: 1; duration: Style.ms(300); easing.type: Easing.OutQuad }
    }
  }

  // Hotwire: live wires, it jolts.
  SequentialAnimation {
    id: zapAnim
    ScriptAction { script: root.rest() }
    SequentialAnimation {
      loops: 7
      ScriptAction {
        script: {
          body.rotation = (Math.random() - 0.5) * 10
          body.x = (Math.random() - 0.5) * Style.space(6)
          body.blink = Math.random() < 0.4 ? 0.6 : 1
        }
      }
      PauseAnimation { duration: Style.ms(35) }
    }
    ScriptAction { script: root.rest() }
  }

  // Low Battery: its gauge empties as the card dims, the last red sliver
  // blinks twice; then it holds on, still at 2%.
  SequentialAnimation {
    id: drainAnim
    ScriptAction { script: { root.rest(); gauge.level = 1; gauge.opacity = 1 } }
    ParallelAnimation {
      NumberAnimation { target: gauge; property: "level"; to: 0.03; duration: Style.ms(300); easing.type: Easing.InQuad }
      NumberAnimation { target: dimmer; property: "opacity"; to: 0.6; duration: Style.ms(300) }
      NumberAnimation { target: body; property: "yScale"; to: 0.88; duration: Style.ms(300); easing.type: Easing.InQuad }
    }
    SequentialAnimation {
      loops: 2
      NumberAnimation { target: gaugeFill; property: "opacity"; to: 0; duration: Style.ms(10) }
      PauseAnimation { duration: Style.ms(60) }
      NumberAnimation { target: gaugeFill; property: "opacity"; to: 1; duration: Style.ms(10) }
      PauseAnimation { duration: Style.ms(60) }
    }
    ParallelAnimation {
      NumberAnimation { target: gauge; property: "opacity"; to: 0; duration: Style.ms(180) }
      NumberAnimation { target: dimmer; property: "opacity"; to: 0; duration: Style.ms(180) }
      NumberAnimation { target: body; property: "yScale"; to: 1; duration: Style.ms(220); easing.type: Easing.OutBack }
    }
  }

  // Error 404: not found for an instant, then back.
  SequentialAnimation {
    id: vanishAnim
    ScriptAction { script: root.rest() }
    NumberAnimation { target: body; property: "blink"; to: 0; duration: Style.ms(70) }
    PauseAnimation { duration: Style.ms(140) }
    ParallelAnimation {
      NumberAnimation { target: body; property: "blink"; to: 1; duration: Style.ms(80) }
      NumberAnimation { target: body; property: "scale"; from: 0.88; to: 1; duration: Style.ms(200); easing.type: Easing.OutBack }
    }
  }

  // Off By One: one step too far, then back in its place.
  SequentialAnimation {
    id: offbyAnim
    ScriptAction { script: root.rest() }
    NumberAnimation { target: body; property: "x"; to: Style.space(12); duration: Style.ms(50); easing.type: Easing.OutQuad }
    PauseAnimation { duration: Style.ms(110) }
    NumberAnimation { target: body; property: "x"; to: 0; duration: Style.ms(180); easing.type: Easing.OutBack }
  }

  // Recursion: a zoom into itself, three levels deep, then the return.
  SequentialAnimation {
    id: recurseAnim
    ScriptAction { script: root.rest() }
    NumberAnimation { target: body; property: "scale"; to: 0.88; duration: Style.ms(60); easing.type: Easing.OutQuad }
    NumberAnimation { target: body; property: "scale"; to: 0.76; duration: Style.ms(60); easing.type: Easing.OutQuad }
    NumberAnimation { target: body; property: "scale"; to: 0.64; duration: Style.ms(60); easing.type: Easing.OutQuad }
    NumberAnimation { target: body; property: "scale"; to: 1; duration: Style.ms(220); easing.type: Easing.OutBack }
  }

  // Hash Collision: its double rushes in and hits it.
  SequentialAnimation {
    id: collideAnim
    ScriptAction { script: { root.rest(); ghost.x = Style.space(46); ghost.opacity = 0.55 } }
    NumberAnimation { target: ghost; property: "x"; to: 0; duration: Style.ms(130); easing.type: Easing.InQuad }
    ParallelAnimation {
      NumberAnimation { target: ghost; property: "opacity"; to: 0; duration: Style.ms(150) }
      SequentialAnimation {
        NumberAnimation { target: body; property: "x"; to: -Style.space(10); duration: Style.ms(50); easing.type: Easing.OutQuad }
        NumberAnimation { target: body; property: "x"; to: 0; duration: Style.ms(200); easing.type: Easing.OutBack }
      }
    }
  }

  // Split Brain: it splits in two halves pulling apart, then heals.
  SequentialAnimation {
    id: splitAnim
    ScriptAction { script: halves.cover(root.drawnActs ? art : face) }
    ParallelAnimation {
      NumberAnimation { target: halves; property: "spread"; to: Style.space(14); duration: Style.ms(110); easing.type: Easing.OutQuad }
      NumberAnimation { target: halves; property: "tilt"; to: 6; duration: Style.ms(110); easing.type: Easing.OutQuad }
    }
    PauseAnimation { duration: Style.ms(120) }
    ParallelAnimation {
      NumberAnimation { target: halves; property: "spread"; to: 0; duration: Style.ms(180); easing.type: Easing.OutBack }
      NumberAnimation { target: halves; property: "tilt"; to: 0; duration: Style.ms(180); easing.type: Easing.OutBack }
    }
    ScriptAction { script: halves.visible = false }
  }

  // Dark Mode: lights off, a beat in the dark, lights on.
  SequentialAnimation {
    id: lightsOutAnim
    ScriptAction { script: root.rest() }
    NumberAnimation { target: dimmer; property: "opacity"; to: 0.9; duration: Style.ms(40) }
    PauseAnimation { duration: Style.ms(220) }
    NumberAnimation { target: dimmer; property: "opacity"; to: 0; duration: Style.ms(150); easing.type: Easing.InQuad }
  }

  // Tiling Manager: it snaps into a square tile, then back.
  SequentialAnimation {
    id: tileAnim
    ScriptAction { script: root.rest() }
    ParallelAnimation {
      NumberAnimation { target: body; property: "yScale"; to: root.width * 1.05 / root.height; duration: Style.ms(70); easing.type: Easing.OutQuad }
      NumberAnimation { target: body; property: "xScale"; to: 1.05; duration: Style.ms(70); easing.type: Easing.OutQuad }
    }
    PauseAnimation { duration: Style.ms(140) }
    ParallelAnimation {
      NumberAnimation { target: body; property: "yScale"; to: 1; duration: Style.ms(220); easing.type: Easing.OutBack }
      NumberAnimation { target: body; property: "xScale"; to: 1; duration: Style.ms(220); easing.type: Easing.OutBack }
    }
  }

  // Super Key, Two Spaces: a key pressed down, and released.
  SequentialAnimation {
    id: pressAnim
    ScriptAction { script: root.rest() }
    ParallelAnimation {
      NumberAnimation { target: body; property: "y"; to: Style.space(6); duration: Style.ms(50); easing.type: Easing.OutQuad }
      NumberAnimation { target: body; property: "yScale"; to: 0.93; duration: Style.ms(50); easing.type: Easing.OutQuad }
    }
    ParallelAnimation {
      NumberAnimation { target: body; property: "y"; to: 0; duration: Style.ms(140); easing.type: Easing.OutBack }
      NumberAnimation { target: body; property: "yScale"; to: 1; duration: Style.ms(140); easing.type: Easing.OutBack }
    }
  }

  // Energy Drink: far too much caffeine, all at once.
  SequentialAnimation {
    id: fizzAnim
    ScriptAction { script: root.rest() }
    SequentialAnimation {
      loops: 10
      ScriptAction {
        script: {
          body.x = (Math.random() - 0.5) * Style.space(20)
          body.y = (Math.random() - 0.5) * Style.space(12)
          body.rotation = (Math.random() - 0.5) * 18
          body.scale = 1 + Math.random() * 0.1
        }
      }
      PauseAnimation { duration: Style.ms(32) }
    }
    ScriptAction { script: root.rest() }
  }

  // Hype Cycle: the peak of inflated expectations, then the trough.
  SequentialAnimation {
    id: hypeAnim
    ScriptAction { script: root.rest() }
    ParallelAnimation {
      NumberAnimation { target: body; property: "y"; to: -Style.space(44); duration: Style.ms(200); easing.type: Easing.OutQuad }
      NumberAnimation { target: body; property: "scale"; to: 1.12; duration: Style.ms(200); easing.type: Easing.OutQuad }
    }
    ParallelAnimation {
      NumberAnimation { target: body; property: "y"; to: Style.space(8); duration: Style.ms(180); easing.type: Easing.InQuad }
      NumberAnimation { target: body; property: "scale"; to: 0.94; duration: Style.ms(180); easing.type: Easing.InQuad }
    }
    ParallelAnimation {
      NumberAnimation { target: body; property: "y"; to: 0; duration: Style.ms(140); easing.type: Easing.OutQuad }
      NumberAnimation { target: body; property: "scale"; to: 1; duration: Style.ms(140); easing.type: Easing.OutQuad }
    }
  }

  // Hype Cycle, drawn: the balloon alone soars out of the card, swaying,
  // then drops below its place and settles back.
  SequentialAnimation {
    id: balloonAnim
    ScriptAction { script: root.rest() }
    ParallelAnimation {
      NumberAnimation { target: body; property: "y"; to: -Style.space(90); duration: Style.ms(280); easing.type: Easing.OutQuad }
      SequentialAnimation {
        NumberAnimation { target: body; property: "rotation"; to: -8; duration: Style.ms(140); easing.type: Easing.InOutSine }
        NumberAnimation { target: body; property: "rotation"; to: 6; duration: Style.ms(140); easing.type: Easing.InOutSine }
      }
    }
    ParallelAnimation {
      NumberAnimation { target: body; property: "y"; to: Style.space(14); duration: Style.ms(220); easing.type: Easing.InQuad }
      NumberAnimation { target: body; property: "rotation"; to: 0; duration: Style.ms(220) }
    }
    NumberAnimation { target: body; property: "y"; to: 0; duration: Style.ms(200); easing.type: Easing.OutBack }
  }

  // Bit Twiddling: flipped over, mirror image, and flipped back.
  SequentialAnimation {
    id: flipAnim
    ScriptAction { script: root.rest() }
    NumberAnimation { target: body; property: "turn"; from: 0; to: 360; duration: Style.ms(340); easing.type: Easing.InOutQuad }
    ScriptAction { script: body.turn = 0 }
  }

  // ---- leaving the row (leave): each ends gone.

  // What it says as it goes, held while it goes.
  SequentialAnimation {
    id: exitTextAnim
    ParallelAnimation {
      NumberAnimation { target: popup; property: "opacity"; to: 1; duration: Style.ms(60) }
      NumberAnimation { target: popup; property: "scale"; from: 1.4; to: 1; duration: Style.ms(200); easing.type: Easing.OutBack }
    }
    PauseAnimation { duration: Style.ms(1100) }
    NumberAnimation { target: popup; property: "opacity"; to: 0; duration: Style.ms(250) }
  }

  // Broken (Beta Release…): it comes loose, hangs a moment, and falls.
  SequentialAnimation {
    id: fallAnim
    NumberAnimation { target: body; property: "rotation"; to: 9; duration: Style.ms(110); easing.type: Easing.OutQuad }
    NumberAnimation { target: body; property: "rotation"; to: 5; duration: Style.ms(160); easing.type: Easing.InOutSine }
    PauseAnimation { duration: Style.ms(520) }
    ParallelAnimation {
      NumberAnimation { target: body; property: "y"; to: Style.space(420); duration: Style.ms(620); easing.type: Easing.InQuad }
      NumberAnimation { target: body; property: "rotation"; to: 40; duration: Style.ms(620); easing.type: Easing.InQuad }
      NumberAnimation { target: body; property: "blink"; to: 0; duration: Style.ms(620); easing.type: Easing.InQuad }
    }
    PauseAnimation { duration: Style.ms(450) }
    ScriptAction { script: root.gone = true }
  }

  // Stable Release breaking: it trembles, cracks in two, and the pieces fall.
  SequentialAnimation {
    id: shatterAnim
    SequentialAnimation {
      loops: 5
      NumberAnimation { target: body; property: "x"; to: Style.space(3); duration: Style.ms(35) }
      NumberAnimation { target: body; property: "x"; to: -Style.space(3); duration: Style.ms(35) }
    }
    NumberAnimation { target: body; property: "x"; to: 0; duration: Style.ms(20) }
    PauseAnimation { duration: Style.ms(250) }
    ScriptAction { script: halves.cover(face) }
    ParallelAnimation {
      NumberAnimation { target: halves; property: "spread"; to: Style.space(30); duration: Style.ms(900); easing.type: Easing.OutQuad }
      NumberAnimation { target: halves; property: "tilt"; to: 28; duration: Style.ms(900); easing.type: Easing.OutQuad }
      NumberAnimation { target: halves; property: "drop"; to: Style.space(420); duration: Style.ms(900); easing.type: Easing.InQuad }
      NumberAnimation { target: halves; property: "opacity"; to: 0; duration: Style.ms(900); easing.type: Easing.InQuad }
    }
    ScriptAction { script: root.gone = true }
  }

  // Eaten by rm -rf node_modules: drained, then sucked into it (exitDx).
  SequentialAnimation {
    id: eatenAnim
    ScriptAction { script: { gauge.level = 1; gauge.opacity = 1 } }
    ParallelAnimation {
      NumberAnimation { target: gauge; property: "level"; to: 0; duration: Style.ms(650); easing.type: Easing.InQuad }
      NumberAnimation { target: dimmer; property: "opacity"; to: 0.6; duration: Style.ms(650) }
      NumberAnimation { target: body; property: "yScale"; to: 0.85; duration: Style.ms(650) }
    }
    PauseAnimation { duration: Style.ms(150) }
    ParallelAnimation {
      NumberAnimation { target: body; property: "x"; to: root.exitDx; duration: Style.ms(380); easing.type: Easing.InBack }
      NumberAnimation { target: body; property: "scale"; to: 0.08; duration: Style.ms(380); easing.type: Easing.InQuad }
      NumberAnimation { target: body; property: "xScale"; to: 0.4; duration: Style.ms(380); easing.type: Easing.InQuad }
    }
    ScriptAction { script: root.gone = true }
  }

  // Wiped by Distro Hopping: formatted, blank from the top, then gone.
  SequentialAnimation {
    id: wipeAnim
    ScriptAction { script: { gauge.progress = true; gauge.level = 0; gauge.opacity = 1 } }
    ParallelAnimation {
      NumberAnimation { target: gauge; property: "level"; to: 1; duration: Style.ms(1000) }
      NumberAnimation { target: wiper; property: "height"; to: face.height; duration: Style.ms(1000) }
    }
    PauseAnimation { duration: Style.ms(200) }
    NumberAnimation { target: gauge; property: "opacity"; to: 0; duration: Style.ms(150) }
    NumberAnimation { target: body; property: "blink"; to: 0; duration: Style.ms(300); easing.type: Easing.InQuad }
    ScriptAction { script: root.gone = true }
  }

  // Btrfs Snapshot, spent: a last snapshot, and it fades up and away.
  SequentialAnimation {
    id: restoreAnim
    ParallelAnimation {
      NumberAnimation { target: shutter; property: "opacity"; to: 0.85; duration: Style.ms(40) }
      NumberAnimation { target: body; property: "scale"; to: 1.08; duration: Style.ms(40) }
    }
    NumberAnimation { target: shutter; property: "opacity"; to: 0; duration: Style.ms(300); easing.type: Easing.OutQuad }
    PauseAnimation { duration: Style.ms(300) }
    ParallelAnimation {
      NumberAnimation { target: body; property: "y"; to: -Style.space(40); duration: Style.ms(650); easing.type: Easing.OutQuad }
      NumberAnimation { target: body; property: "scale"; to: 1.3; duration: Style.ms(650); easing.type: Easing.OutQuad }
      NumberAnimation { target: body; property: "blink"; to: 0; duration: Style.ms(650); easing.type: Easing.InQuad }
    }
    ScriptAction { script: root.gone = true }
  }
}
