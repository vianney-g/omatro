import QtQuick
import QtMultimedia

// The sound effects (app/sounds, WAV). Main plays them by name through
// play(); like Music, it is loaded through a Loader, so a missing Qt
// Multimedia leaves the game silent.
Item {
  id: root

  property bool active: false
  // 0 to 1, as the player sets it (heard on a squared scale).
  property real volume: 0.5

  // Each sound and its own level, to even them out.
  readonly property var levels: ({
    "select": 0.5, "deselect": 0.35, "play": 1, "discard": 1, "draw": 0.6, "deal": 0.9,
    "mult": 0.5, "x-mult": 0.6, "money": 0.8, "debuffed": 0.4,
    "fire-1": 0.6, "fire-2": 0.7, "fire-3": 0.8,
    "blind-won": 0.6, "victory": 0.6, "game-over": 0.3, "boss": 0.8,
    "cash-out": 1, "buy": 0.5, "sell": 1, "reroll": 1, "pack": 1, "pick": 1, "skip": 0.5,
    "use": 0.5, "merge": 0.7, "achievement": 0.7, "found": 0.7, "error": 0.5,
    "card-break": 0.6, "card-change": 0.5, "quake-1": 0.8, "quake-2": 0.8,
    "overheat": 0.5, "magic-smoke": 0.8, "bang-1": 0.6, "bang-2": 1,
    // Jokers' personalities (Main.jokerAct).
    "glitch": 0.45, "core-dumped": 0.55, "squeak": 0.55, "heartbeat": 0.9, "pager": 0.35,
    "stable": 0.4, "fan": 0.5, "stamp": 0.9, "bisect": 0.45, "overflow": 0.45, "ding": 0.5,
    "sip": 0.6, "tick-tock": 0.5, "whoosh": 0.55,
    "train": 0.5, "shutter": 0.9, "zap": 0.5, "low-battery": 0.4, "not-found": 0.35,
    "nudge": 0.6, "echo": 0.55, "clash": 0.85,
    "split": 0.45, "switch": 1, "snap": 0.75, "service": 0.3, "keypress": 0.8, "can": 0.75,
    "hype": 0.3, "bitflip": 0.3,
    // Jokers leaving the row (Main.jokerExit).
    "rewind": 0.6, "shatter": 0.45, "beta-ended": 0.25, "slurp": 0.7, "format": 1,
    // Milestones (Main.playMilestone).
    "throttle": 0.8, "wraparound": 0.6, "reboot": 0.7,
  })
  // The chips steps climb a scale: chips-0 to chips-11.
  readonly property int chipNotes: 12
  property var effects: ({})

  function play(name) {
    var e = effects[name]
    if (!active || !e) return
    e.stop()
    e.play()
  }
  // The n-th chips step of a hand, a note higher each time.
  function chips(n) { play("chips-" + Math.min(n, chipNotes - 1)) }

  Component {
    id: effect
    SoundEffect {
      property real level: 1
      volume: root.volume * root.volume * level
      onStatusChanged: if (status === SoundEffect.Error) console.warn("omatro: can't load " + source)
    }
  }
  Component.onCompleted: {
    var names = Object.keys(levels)
    for (var i = 0; i < chipNotes; i++) names.push("chips-" + i)
    var made = {}
    for (var k = 0; k < names.length; k++) {
      var name = names[k]
      made[name] = effect.createObject(root, {
        source: Qt.resolvedUrl("../sounds/" + name + ".wav"),
        level: levels[name] !== undefined ? levels[name] : 0.5,
      })
    }
    effects = made
  }
}
