import QtQuick
import QtQuick.Particles
import omatro

// The magic smoke escaping a part that burnt out (an Overclocked card that
// breaks): grey puffs rising from the item, swelling and drifting as they
// fade, over everything. `puff(item)`; fill the window with it.
Item {
  id: root

  // Stopped once the last puff is gone: a running system redraws the
  // window at every frame (see Sparks).
  ParticleSystem { id: system; running: false }
  Timer { id: rest; interval: 2600; onTriggered: system.running = false }

  ImageParticle {
    system: system
    source: "qrc:///particleresources/fuzzydot.png"
    color: Util.alpha(Colors.muted, 0.45)
    colorVariation: 0.05
    alphaVariation: 0.2
    rotationVariation: 180
    rotationVelocityVariation: 40
  }

  Emitter {
    id: emitter
    system: system
    enabled: false
    emitRate: 70
    lifeSpan: 1600; lifeSpanVariation: 400
    size: Style.space(26); sizeVariation: Style.space(8)
    endSize: Style.space(90)
    velocity: AngleDirection {
      angle: 270; angleVariation: 25
      magnitude: Style.space(70); magnitudeVariation: Style.space(30)
    }
    // It slows down as it rises, drifting aside.
    acceleration: PointDirection { x: Style.space(12); y: Style.space(20); xVariation: Style.space(10) }
  }

  function puff(item) {
    if (!item) return
    var p = item.mapToItem(root, item.width / 2, item.height / 2)
    emitter.width = item.width * 0.6
    emitter.height = item.height * 0.4
    emitter.x = p.x - emitter.width / 2
    emitter.y = p.y - emitter.height / 2
    system.running = true
    rest.restart()
    emitter.pulse(Style.ms(450))
  }
}
