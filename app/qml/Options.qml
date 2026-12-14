import QtQuick
import omatro

// Settings (O, from anywhere): language, music and sound volumes, the
// theme (the system's, or one of the game's), the wallpaper, the speed of the animations, the effects (full or sober:
// no screen shaking, no joker motions), the guide (shown again); then every
// key of the game, and the version.
Rectangle {
  id: root

  property bool music: true
  property real musicVolume: 0.5
  property bool sounds: true
  property real soundVolume: 0.5
  property bool wallpaper: true
  property int animationSpeed: 1
  property bool soberEffects: false
  // The forced theme's id ("": the system's), and the built-in ones.
  property string theme: ""
  property var themes: []
  signal themeSet(string id)
  signal toggleWallpaper()
  signal animationSpeedSet(int speed)
  signal soberEffectsSet(bool sober)
  signal guideAgain()
  signal close()
  signal language(string lang)
  signal toggleMusic()
  signal musicVolumeSet(real volume)
  signal toggleSounds()
  signal soundVolumeSet(real volume)

  color: Util.alpha(Colors.background, 0.92)

  // The keys, by moment of the game: [keys, what they do].
  readonly property var keys: [
    { title: "In a blind", keys: [
      ["1-9, 0", "choose cards"], ["Enter", "play the hand"], ["D", "discard"],
      ["Tab", "sort by rank or suit"], ["Shift+←/→", "move the selected card"] ] },
    { title: "Before a blind", keys: [
      ["Enter", "play it"], ["S", "skip it, for its badge"], ["B", "reroll the boss"] ] },
    { title: "In the shop", keys: [
      ["1-9", "buy: offers, packs, then pull requests"], ["Shift+1-9", "buy and use at once"],
      ["R", "reroll"], ["Enter", "next blind"] ] },
    { title: "In a pack", keys: [
      ["1-5", "install"], ["Shift+1-5", "install, with cards selected"], ["Ctrl+C, Esc", "skip the pack"] ] },
    { title: "Anywhere", keys: [
      ["J, Shift+←/→", "choose a joker, move it"], ["X", "sell the chosen joker"],
      ["Ctrl+1-9", "apply a consumable"], ["Ctrl+Shift+1-9", "sell a consumable"],
      ["I", "fastfetch"], ["P", "the deck"], ["A", "animation speed"], ["T", "theme"], ["C", "collection"], ["Ctrl+N", "new game"], ["O", "settings"], ["Ctrl+Q", "quit"] ] },
  ]

  // Key names as the keyboard reads in the language (Maj, Entrée…).
  function keyName(keys) {
    return keys.replace("Shift", I18n.tr("Shift")).replace("Enter", I18n.tr("Enter")).replace("Esc", I18n.tr("Esc"))
  }

  MouseArea { anchors.fill: parent; onClicked: root.close() }

  component Label: Text {
    color: Colors.foreground
    font.family: Style.font.family
    font.pixelSize: Style.font.body
  }

  component Heading: Text {
    color: Colors.accent
    font.family: Style.font.family
    font.pixelSize: Style.font.heading
    font.bold: true
  }

  component KeySection: Column {
    property var section
    spacing: Style.spacing.sm
    Label { text: I18n.tr(section.title); color: Colors.muted }
    Repeater {
      model: section.keys
      Row {
        Label { width: Style.space(150); text: root.keyName(modelData[0]); font.bold: true }
        Label { text: I18n.tr(modelData[1]) }
      }
    }
  }

  Rectangle {
    anchors.centerIn: parent
    width: content.implicitWidth + 2 * Style.spacing.huge
    height: content.implicitHeight + 2 * Style.spacing.huge
    radius: Style.cornerRadius
    color: Colors.background
    border.width: Style.normalBorderWidth
    border.color: Colors.accent

    // Clicks inside the panel do not close it.
    MouseArea { anchors.fill: parent }

    Column {
      id: content
      anchors { left: parent.left; top: parent.top; margins: Style.spacing.huge }
      spacing: Style.spacing.xxl

      Row {
        spacing: Style.spacing.xxl
        Text {
          text: I18n.tr("Settings")
          color: Colors.accent
          font.family: Style.font.family
          font.pixelSize: Style.font.displayLarge
          font.bold: true
        }
        Text {
          anchors.baseline: parent.children[0].baseline
          text: I18n.tr("O or Esc: close")
          color: Colors.muted
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
          font.italic: true
        }
      }

      Grid {
        columns: 2
        columnSpacing: Style.spacing.xxl
        rowSpacing: Style.spacing.lg
        verticalItemAlignment: Grid.AlignVCenter

        Label { text: I18n.tr("Language (L)"); color: Colors.muted }
        Row {
          spacing: Style.spacing.md
          Repeater {
            model: I18n.languages
            Button {
              compact: true
              text: modelData.name
              bordered: modelData.id === I18n.lang
              onClicked: root.language(modelData.id)
            }
          }
        }
        Label { text: I18n.tr("Music (M, ←/→)"); color: Colors.muted }
        VolumeControl {
          active: root.music
          volume: root.musicVolume
          onToggled: root.toggleMusic()
          onVolumeChosen: function(v) { root.musicVolumeSet(v) }
        }
        Label { text: I18n.tr("Sounds (Shift+M, Shift+←/→)"); color: Colors.muted }
        VolumeControl {
          active: root.sounds
          volume: root.soundVolume
          onToggled: root.toggleSounds()
          onVolumeChosen: function(v) { root.soundVolumeSet(v) }
        }
        Label { text: I18n.tr("Theme (T)"); color: Colors.muted }
        Column {
          spacing: Style.spacing.sm
          Flow {
            width: Style.space(560)
            spacing: Style.spacing.md
            Button {
              compact: true
              text: I18n.tr("System")
              bordered: root.theme === ""
              onClicked: root.themeSet("")
            }
            Repeater {
              model: root.themes
              Button {
                compact: true
                text: modelData.name
                bordered: modelData.id === root.theme
                onClicked: root.themeSet(modelData.id)
              }
            }
          }
          Repeater {
            model: root.themes.filter(function(t) { return t.colorblind })
            Label {
              text: modelData.name + " · " + I18n.tr("colorblind-friendly")
              color: Colors.muted
              font.pixelSize: Style.font.caption
              font.italic: true
            }
          }
        }
        // A forced theme shows no wallpaper (it goes with the system's
        // colours): the row is greyed out, the setting kept for later.
        Label {
          text: I18n.tr("Wallpaper (W)")
          color: Colors.muted
          opacity: root.theme === "" ? 1 : 0.5
        }
        Button {
          compact: true
          enabled: root.theme === ""
          opacity: enabled ? 1 : 0.5
          bordered: root.wallpaper
          text: I18n.tr(root.wallpaper ? "Shown" : "Hidden")
          onClicked: root.toggleWallpaper()
        }
        Label { text: I18n.tr("Animations (A)"); color: Colors.muted }
        Row {
          spacing: Style.spacing.md
          Repeater {
            model: [1, 2, 4]
            Button {
              compact: true
              text: "×" + modelData
              bordered: modelData === root.animationSpeed
              onClicked: root.animationSpeedSet(modelData)
            }
          }
        }
        Label { text: I18n.tr("Effects"); color: Colors.muted }
        Row {
          spacing: Style.spacing.md
          Repeater {
            model: [false, true]
            Button {
              compact: true
              text: I18n.tr(modelData ? "Sober" : "Full")
              bordered: modelData === root.soberEffects
              onClicked: root.soberEffectsSet(modelData)
            }
          }
        }
        Label { text: I18n.tr("Guide"); color: Colors.muted }
        Button {
          compact: true
          text: I18n.tr("Show it again")
          onClicked: root.guideAgain()
        }
      }

      Heading { text: I18n.tr("Keys") }
      Row {
        spacing: Style.space(40)
        Column {
          spacing: Style.spacing.xl
          KeySection { section: root.keys[0] }
          KeySection { section: root.keys[1] }
          KeySection { section: root.keys[3] }
        }
        Column {
          spacing: Style.spacing.xl
          KeySection { section: root.keys[2] }
          KeySection { section: root.keys[4] }
        }
      }

      // The version, set by main.rs from Cargo.toml (also: omatro --version).
      Label {
        text: "omatro " + Qt.application.version
        color: Colors.muted
        font.pixelSize: Style.font.caption
      }
    }
  }
}
