import QtQuick
import omatro
import "Labels.js" as Labels
import "Drawn.js" as Drawn

// The collection over everything: a tab per family of items, found ones with
// their text, the others as "?", hidden ones with the achievement that
// unlocks them; the achievements; the stats and the history of the games.
// C or Escape closes, arrows switch tabs.
Rectangle {
  id: root

  property var collection: null
  property int tab: 0
  signal close()

  color: Util.alpha(Colors.background, 0.96)

  readonly property var families: collection ? collection.families : []
  readonly property var stats: collection ? collection.stats : null
  readonly property var history: collection ? collection.history : []
  // After the families: the achievements, the stats, the history.
  readonly property int achievementsTab: families.length
  readonly property int statsTab: families.length + 1
  readonly property int historyTab: families.length + 2
  readonly property int tabs: families.length + 3
  readonly property bool onAchievements: tab === achievementsTab
  readonly property bool onGrid: tab <= achievementsTab
  readonly property var items: onAchievements ? (collection ? collection.achievements : [])
    : (onGrid && families.length ? families[tab].items : [])
  readonly property Flickable view: tab === statsTab ? statsView : tab === historyTab ? historyView : grid

  function move(step) { tab = (tab + step + tabs) % tabs; view.contentY = 0 }
  function scroll(step) {
    view.contentY = Math.max(0, Math.min(view.contentHeight - view.height,
                                         view.contentY + step * Style.space(120)))
  }
  // 33% in English, 33 % in French.
  function percent(part, whole) {
    return whole ? Math.round(100 * part / whole) + (I18n.lang === "fr" ? "\u00a0%" : "%") : "–"
  }
  // An example of each poker hand: its cards ("KH" for the king of hearts),
  // then how many of the first ones make the hand (the rest are kickers).
  readonly property var handExamples: ({
    high_card: ["AS 9H 7D 4C 2S", 1],
    pair: ["KH KS 9D 5C 2H", 2],
    two_pair: ["JH JC 4S 4D 9H", 4],
    three_of_a_kind: ["7S 7H 7D KC 3S", 3],
    straight: ["9H 8C 7S 6D 5H", 5],
    flush: ["KD 10D 8D 5D 2D", 5],
    full_house: ["QS QH QC 6D 6S", 5],
    four_of_a_kind: ["5H 5D 5C 5S JH", 4],
    straight_flush: ["9S 8S 7S 6S 5S", 5],
    five_of_a_kind: ["8H 8D 8C 8S 8D", 5],
    majestic_monolith: ["QH QH QH 4H 4H", 5],
    fork_bomb: ["7S 7S 7S 7S 7S", 5]
  })
  function handExample(id) {
    var ex = handExamples[id]
    if (!ex) return null
    var suits = { H: "hearts", D: "diamonds", C: "clubs", S: "spades" }
    var faces = { J: 11, Q: 12, K: 13, A: 14 }
    return ex[0].split(" ").map(function(c, i) {
      var r = c.slice(0, -1)
      return { rank: faces[r] || Number(r), suit: suits[c.slice(-1)], scores: i < ex[1] }
    })
  }

  // A small card: its rank over its suit, in the suit's colour.
  component MiniCard: Rectangle {
    property int rank: 14
    property string suit: "spades"
    height: Math.round(width * 1.4)
    radius: Math.max(2, Math.round(Style.cornerRadius / 2))
    color: Qt.tint(Colors.background, Util.alpha(Colors.foreground, 0.06))
    border.width: Style.normalBorderWidth
    border.color: Style.normalBorderColor
    Column {
      anchors.centerIn: parent
      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        text: Labels.rank(rank)
        color: Colors.suit(suit)
        font.family: Style.font.family
        font.pixelSize: Style.font.body
        font.bold: true
      }
      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        text: Labels.suit(suit)
        color: Colors.suit(suit)
        font.family: Style.font.family
        font.pixelSize: Style.font.body
      }
    }
  }

  function deckName(deck) { return deck === null ? I18n.tr("Plain deck") : deck }

  MouseArea { anchors.fill: parent; onClicked: root.close() }

  component Header: Text {
    color: Colors.muted
    font.family: Style.font.family
    font.pixelSize: Style.font.caption
  }

  Rectangle {
    anchors { fill: parent; margins: Style.spacing.huge }
    radius: Style.cornerRadius
    color: Colors.background
    border.width: Style.normalBorderWidth
    border.color: Colors.accent

    // Clicks inside the panel do not close it.
    MouseArea { anchors.fill: parent }

    Column {
      id: top
      anchors { left: parent.left; right: parent.right; top: parent.top; margins: Style.spacing.huge }
      spacing: Style.spacing.xl

      Row {
        spacing: Style.spacing.xxl
        Text {
          id: title
          text: I18n.tr("collection")
          color: Colors.accent
          font.family: Style.font.family
          font.pixelSize: Style.font.displayLarge
          font.bold: true
        }
        Header {
          anchors.baseline: title.baseline
          text: (root.collection ? I18n.tr("{found} / {total} found", {
              found: Labels.number(root.collection.found), total: Labels.number(root.collection.total) }) + " · " : "")
            + I18n.tr("←/→: tab · ↑/↓: scroll · C or Esc: close")
          font.italic: true
        }
      }

      // The tabs, with what each one found.
      Flow {
        width: parent.width
        spacing: Style.spacing.md
        Repeater {
          model: root.collection ? root.tabs : 0
          Rectangle {
            readonly property bool chosen: index === root.tab
            readonly property var family: index < root.families.length ? root.families[index] : null
            readonly property string label: family ? family.name + "  " + family.found + "/" + family.total
              : index === root.achievementsTab ? I18n.tr("Achievements") + "  "
                + root.collection.achievements.filter(function(a) { return a.done }).length
                + "/" + root.collection.achievements.length
              : index === root.statsTab ? I18n.tr("Stats")
              : I18n.tr("History") + "  " + root.history.length
            width: tabLabel.implicitWidth + 2 * Style.spacing.lg
            height: tabLabel.implicitHeight + 2 * Style.spacing.sm
            radius: Style.cornerRadius
            color: chosen ? Qt.tint(Colors.background, Util.alpha(Colors.accent, 0.15)) : Style.normalFill
            border.width: chosen ? Style.space(2) : Style.normalBorderWidth
            border.color: chosen ? Colors.accent : Style.normalBorderColor
            Text {
              id: tabLabel
              anchors.centerIn: parent
              text: label
              color: chosen ? Colors.accent : Colors.foreground
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
            }
            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: { root.tab = index; root.view.contentY = 0 }
            }
          }
        }
      }
    }

    GridView {
      id: grid
      anchors {
        left: parent.left; right: parent.right; top: top.bottom; bottom: parent.bottom
        margins: Style.spacing.huge
      }
      clip: true
      visible: root.onGrid
      model: root.items
      readonly property int columns: Math.max(1, Math.floor(width / Style.space(210)))
      cellWidth: Math.floor(width / columns)
      cellHeight: Style.space(126)
      boundsBehavior: Flickable.StopAtBounds

      delegate: Item {
        width: grid.cellWidth
        height: grid.cellHeight
        Loader {
          anchors { fill: parent; margins: Style.spacing.sm }
          sourceComponent: root.onAchievements ? achievementTile : itemTile
          property var entry: modelData
        }
      }
    }

    // The stats: totals, then per deck and per hand type.
    Flickable {
      id: statsView
      anchors.fill: grid
      visible: root.tab === root.statsTab
      clip: true
      contentHeight: statsColumn.height
      boundsBehavior: Flickable.StopAtBounds

      Column {
        id: statsColumn
        width: parent.width
        spacing: Style.spacing.xl
        readonly property var s: root.stats

        Header {
          visible: !statsColumn.s || statsColumn.s.games + statsColumn.s.hands_played === 0
          text: I18n.tr("No game yet.")
        }

        Flow {
          width: parent.width
          spacing: Style.spacing.md
          visible: statsColumn.s !== null
          Repeater {
            model: statsColumn.s ? [
              [I18n.tr("Games"), Labels.number(statsColumn.s.games)],
              [I18n.tr("Won"), Labels.number(statsColumn.s.won) + " (" + root.percent(statsColumn.s.won, statsColumn.s.games) + ")"],
              [I18n.tr("Lost"), Labels.number(statsColumn.s.lost)],
              [I18n.tr("Abandoned"), Labels.number(statsColumn.s.abandoned)],
              [I18n.tr("Win streak (now / best)"), Labels.number(statsColumn.s.streak) + " / " + Labels.number(statsColumn.s.best_streak)],
              [I18n.tr("Best ante"), Labels.number(statsColumn.s.best_ante)],
              [I18n.tr("Best hand"), Labels.number(statsColumn.s.best_hand)],
              [I18n.tr("Blinds won"), Labels.number(statsColumn.s.blinds_won)],
              [I18n.tr("Hands played"), Labels.number(statsColumn.s.hands_played)],
              [I18n.tr("Jokers sold"), Labels.number(statsColumn.s.jokers_sold)]
            ] : []
            Rectangle {
              width: Style.space(190)
              height: tileColumn.implicitHeight + 2 * Style.spacing.lg
              radius: Style.cornerRadius
              color: Style.normalFill
              border.width: Style.normalBorderWidth
              border.color: Style.normalBorderColor
              Column {
                id: tileColumn
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: Style.spacing.lg }
                Text {
                  width: parent.width
                  elide: Text.ElideRight
                  text: modelData[1]
                  color: Colors.accent
                  font.family: Style.font.family
                  font.pixelSize: Style.font.title
                  font.bold: true
                  // French thousands spaces come from a taller fallback font.
                  lineHeightMode: Text.FixedHeight
                  lineHeight: Math.ceil(font.pixelSize * 1.3)
                }
                Header { width: parent.width; elide: Text.ElideRight; text: modelData[0] }
              }
            }
          }
        }

        // Per deck: a table, most played first.
        Column {
          width: parent.width
          spacing: Style.spacing.sm
          visible: statsColumn.s !== null && statsColumn.s.decks.length > 0
          readonly property var widths: [Style.space(220), Style.space(90), Style.space(110), Style.space(110), Style.space(160)]
          Text {
            text: I18n.tr("Decks")
            color: Colors.accent
            font.family: Style.font.family
            font.pixelSize: Style.font.subtitle
            font.bold: true
          }
          Repeater {
            model: statsColumn.s ? [null].concat(statsColumn.s.decks) : []
            Row {
              readonly property bool head: modelData === null
              readonly property var cells: head
                ? [I18n.tr("Deck"), I18n.tr("Games"), I18n.tr("Won"), I18n.tr("Best ante"), I18n.tr("Best level")]
                : [root.deckName(modelData.deck), Labels.number(modelData.games),
                   Labels.number(modelData.won) + " (" + root.percent(modelData.won, modelData.games) + ")",
                   Labels.number(modelData.best_ante), modelData.best_stake || "–"]
              Repeater {
                model: parent.cells
                Text {
                  width: parent.parent.widths[index]
                  elide: Text.ElideRight
                  text: modelData
                  color: parent.head ? Colors.muted : Colors.foreground
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                }
              }
            }
          }
        }

        // Per hand type: how often, as a bar against the most played.
        Column {
          width: parent.width
          spacing: Style.spacing.sm
          visible: statsColumn.s !== null && statsColumn.s.hands.length > 0
          Text {
            text: I18n.tr("Hand types")
            color: Colors.accent
            font.family: Style.font.family
            font.pixelSize: Style.font.subtitle
            font.bold: true
          }
          Repeater {
            model: statsColumn.s ? statsColumn.s.hands : []
            Row {
              spacing: Style.spacing.md
              Text {
                width: Style.space(220)
                elide: Text.ElideRight
                text: modelData.hand_name
                color: Colors.foreground
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
              }
              Text {
                width: Style.space(90)
                horizontalAlignment: Text.AlignRight
                text: Labels.number(modelData.played)
                color: Colors.foreground
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
              }
              Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(Style.space(2), Style.space(300) * modelData.played / statsColumn.s.hands[0].played)
                height: Style.space(8)
                radius: height / 2
                color: Util.alpha(Colors.accent, 0.6)
              }
            }
          }
        }
      }
    }

    // The history: the latest games, the last one first.
    ListView {
      id: historyView
      anchors.fill: grid
      visible: root.tab === root.historyTab
      clip: true
      spacing: Style.spacing.md
      boundsBehavior: Flickable.StopAtBounds
      model: root.history

      Header {
        visible: root.history.length === 0
        text: I18n.tr("No game yet.")
      }

      delegate: Rectangle {
        readonly property var g: modelData
        readonly property color tint: g.outcome === "won" ? Colors.accent
          : g.outcome === "lost" ? Colors.urgent : Colors.muted
        width: historyView.width
        height: gameColumn.implicitHeight + 2 * Style.spacing.lg
        radius: Style.cornerRadius
        color: Style.normalFill
        border.width: Style.normalBorderWidth
        border.color: Util.alpha(tint, 0.6)

        Column {
          id: gameColumn
          anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: Style.spacing.lg }
          spacing: Style.spacing.xs
          Row {
            width: parent.width
            spacing: Style.spacing.lg
            Text {
              text: g.outcome === "won" ? I18n.tr("Victory") : g.outcome === "lost" ? I18n.tr("Defeat") : I18n.tr("Left")
              color: tint
              font.family: Style.font.family
              font.pixelSize: Style.font.body
              font.bold: true
            }
            Text {
              text: I18n.tr("Ante {n}", { n: g.ante }) + " · " + root.deckName(g.deck) + " · " + g.stake
              color: Colors.foreground
              font.family: Style.font.family
              font.pixelSize: Style.font.body
            }
            Header {
              text: Qt.formatDateTime(new Date(g.ended * 1000), "yyyy-MM-dd hh:mm") + " · " + I18n.tr("seed {seed}", { seed: g.seed_code })
            }
          }
          Text {
            width: parent.width
            elide: Text.ElideRight
            text: I18n.tr("Best hand: {score}", { score: Labels.number(g.best_hand) })
              + (g.hand_name ? " · " + I18n.tr("Most played: {hand}", { hand: g.hand_name }) : "")
              + (g.boss ? " · " + I18n.tr("Ended by {boss}", { boss: g.boss }) : "")
            color: Colors.foreground
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
          }
          Header {
            width: parent.width
            elide: Text.ElideRight
            text: g.jokers.length ? g.jokers.join(", ") : I18n.tr("No joker")
          }
        }
      }
    }
  }

  // An item: its text once found; "?" (or "?????" for secrets) before; the
  // achievement it waits for when hidden.
  Component {
    id: itemTile
    Rectangle {
      id: tile
      readonly property var e: parent.entry
      readonly property bool found: e.state === "found"
      // A joker or boss found and drawn, or a theme, oligarchy card, command or pack with a picture:
      // its drawing and name; hovered, its full view beside it (Peek).
      readonly property bool drawn: found && tileArt.ready
      readonly property string family: e.id.slice(0, e.id.indexOf(":"))
      readonly property string itemId: e.id.slice(e.id.indexOf(":") + 1)
      // Where a drawn oligarchy card or command is (JokerArt's family).
      readonly property string drawing: family === "oligarchy" ? "oligarchy"
        : family === "command" ? "commands" : family === "pack" ? "packs"
        : family === "voucher" ? "vouchers" : ""
      // Its drawing's id: a pull request's pair's, named after the first.
      readonly property string artId: e.follows ? e.follows : itemId
      readonly property bool pictured: found
        && (family === "theme" ? Drawn.themes[itemId] === true
          : drawing !== "" && Drawn[drawing][artId] === true)
      readonly property var consumable: pictured ? {
        kind: family === "pack" ? "package" : family === "voucher" ? "pull request" : family, id: itemId, name: e.name, description: e.description || "",
        quip: e.quip || "", current: null, transparent: false } : null
      // A deck or a badge found: its sign (DeckMark, BadgeIcon).
      readonly property bool marked: found && (family === "deck" || family === "tag")
      readonly property var deck: marked ? {
        kind: family === "tag" ? "badge" : "deck", id: itemId, name: e.name, description: e.description || "",
        quip: e.quip || "", current: null, transparent: false } : null
      // A boss found: its portrait, as a joker's drawing (art/bosses).
      readonly property var boss: found && family === "boss" ? {
        kind: "boss", id: itemId, name: e.name, description: e.description || "",
        quip: e.quip || "", current: null, transparent: false } : null
      readonly property var joker: found && e.id.indexOf("joker:") === 0 ? {
        kind: "joker", id: e.id.slice(6), name: e.name, description: e.description || "",
        quip: e.quip || "", rarity: e.rarity, rarity_name: e.rarity_name,
        edition: null, stickers: [], bonus: null, current: null } : null
      // Card modifiers found: an enhancement on a card (CardView), a seal's
      // symbol (SealMark), an edition on the tile itself (EditionLayer).
      readonly property string modifier: found && (family === "enhancement" || family === "seal"
        || family === "edition") ? family : ""
      // A poker hand found: an example of it in small cards.
      readonly property var example: found && family === "hand" ? root.handExample(itemId) : null
      readonly property color tint: !e.rarity ? Colors.foreground
        : e.rarity === "extra" ? Colors.accent
        : e.rarity === "core" ? Colors.foreground : Colors.urgent
      radius: Style.cornerRadius
      // Opaque under an edition, whose shadow would show through.
      color: !found ? "transparent"
        : modifier === "edition" ? Qt.tint(Colors.background, Style.normalFill) : Style.normalFill
      border.width: Style.normalBorderWidth
      border.color: e.state === "locked" ? Colors.urgent
        : modifier === "edition" ? Util.alpha(Colors.accent, 0.6) : Style.normalBorderColor
      opacity: found ? 1 : 0.7

      // The edition, under the tile (its shadow) and inside it, under the text.
      EditionLayer {
        anchors.fill: parent
        z: -1
        behind: true
        kind: tile.modifier === "edition" ? tile.itemId : ""
      }
      EditionLayer {
        anchors.fill: parent
        kind: tile.modifier === "edition" ? tile.itemId : ""
      }

      Row {
        visible: parent.drawn || parent.pictured || parent.marked
        anchors { fill: parent; margins: Style.spacing.sm }
        spacing: Style.spacing.md
        JokerArt {
          id: tileArt
          visible: tile.drawn
          anchors.verticalCenter: parent.verticalCenter
          width: parent.height
          height: parent.height
          family: tile.boss ? "bosses" : "jokers"
          jokerId: joker ? joker.id : tile.boss ? tile.itemId : ""
        }
        DeckMark {
          id: tileMark
          visible: tile.marked && tile.family === "deck"
          anchors.verticalCenter: parent.verticalCenter
          // Smaller than the tile: a sign, not a picture.
          width: visible ? Math.round(parent.height * 0.7) : 0
          height: width
          deck: visible ? tile.itemId : ""
        }
        BadgeIcon {
          id: tileIcon
          visible: tile.marked && tile.family === "tag"
          anchors.verticalCenter: parent.verticalCenter
          width: visible ? Math.round(parent.height * 0.5) : 0
          height: width
          tag: visible ? tile.itemId : ""
        }
        Item {
          id: tilePicture
          visible: tile.pictured
          anchors.verticalCenter: parent.verticalCenter
          // At most half the tile: the name keeps room for its longest word.
          width: Math.min(Math.round(parent.height * 64 / 40), Math.round(parent.width / 2))
          height: Math.round(width * 40 / 64)
          Image {
            anchors.fill: parent
            visible: tile.family === "theme"
            smooth: false
            source: tile.pictured && tile.family === "theme" ? "../art/themes/" + tile.itemId + ".png" : ""
          }
          JokerArt {
            anchors.fill: parent
            visible: tile.drawing !== ""
            family: tile.drawing || "oligarchy"
            jokerId: tile.pictured && tile.drawing !== "" ? tile.artId : ""
          }
        }
        Text {
          anchors.verticalCenter: parent.verticalCenter
          width: parent.width - (tile.drawn ? tileArt.width : tile.marked ? tileMark.width + tileIcon.width : tilePicture.width) - parent.spacing
          wrapMode: Text.WordWrap
          text: e.name || ""
          color: tint
          font.family: Style.font.family
          font.pixelSize: Style.font.body
          font.bold: true
        }
      }

      // Beside the text: an ace of spades with the enhancement, or the seal.
      Item {
        id: tileSide
        visible: tile.modifier === "enhancement" || tile.modifier === "seal"
        anchors { left: parent.left; top: parent.top; bottom: parent.bottom; margins: Style.spacing.sm }
        width: visible ? Math.round(height / 1.4) : 0
        CardView {
          visible: tile.modifier === "enhancement"
          anchors.centerIn: parent
          width: parent.width
          card: visible ? { rank: 14, suit: "spades", enhancement: tile.itemId } : null
          interactive: false
          showTip: false
        }
        SealMark {
          visible: tile.modifier === "seal"
          anchors.centerIn: parent
          kind: visible ? tile.itemId : ""
          pixelSize: Style.font.display
        }
      }

      Column {
        visible: parent.found && !parent.drawn && !parent.pictured && !parent.marked
        anchors {
          fill: parent; margins: Style.spacing.lg
          leftMargin: tileSide.visible ? tileSide.width + Style.spacing.sm + Style.spacing.md : Style.spacing.lg
        }
        spacing: Style.spacing.xs
        Text {
          width: parent.width
          elide: Text.ElideRight
          text: e.name || ""
          color: tint
          font.family: Style.font.family
          font.pixelSize: Style.font.body
          font.bold: true
        }
        // A poker hand: five small cards, those that don't count dimmed.
        Row {
          visible: tile.example !== null
          spacing: Style.space(3)
          Repeater {
            model: tile.example || []
            MiniCard {
              required property var modelData
              width: Math.floor((tile.width - 2 * Style.spacing.lg - 4 * Style.space(3)) / 5)
              rank: modelData.rank
              suit: modelData.suit
              opacity: modelData.scores ? 1 : 0.4
            }
          }
        }
        Text {
          width: parent.width
          visible: text !== ""
          wrapMode: Text.WordWrap
          maximumLineCount: 3
          elide: Text.ElideRight
          textFormat: Text.StyledText
          text: e.description ? Labels.highlight(e.description, Hints.terms, e.name) : ""
          color: Colors.foreground
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
        }
        Text {
          width: parent.width
          wrapMode: Text.WordWrap
          maximumLineCount: 2
          elide: Text.ElideRight
          text: e.quip || ""
          color: Colors.muted
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
          font.italic: true
        }
      }

      Column {
        visible: !parent.found
        anchors.centerIn: parent
        width: parent.width - 2 * Style.spacing.lg
        spacing: Style.spacing.sm
        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          text: e.secret ? "?????" : "?"
          color: e.state === "locked" ? Colors.urgent : Colors.muted
          font.family: Style.font.family
          font.pixelSize: Style.font.display
          font.bold: true
        }
        Text {
          width: parent.width
          horizontalAlignment: Text.AlignHCenter
          wrapMode: Text.WordWrap
          text: e.state === "locked"
            ? I18n.tr("Hidden: {achievement}", { achievement: e.achievement }) + "\n" + I18n.tr(e.condition)
            : I18n.tr("Not found yet")
          color: Colors.muted
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
        }
      }

      MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        onContainsMouseChanged: parent.marked
          ? (containsMouse ? Peek.showConsumable(parent, parent.deck, "") : Peek.hide(parent))
          : parent.drawn && parent.boss
          ? (containsMouse ? Peek.showConsumable(parent, parent.boss, "") : Peek.hide(parent))
          : parent.drawn
          ? (containsMouse ? Peek.showJoker(parent, parent.joker, null, false) : Peek.hide(parent))
          : parent.pictured
          ? (containsMouse ? Peek.showConsumable(parent, parent.consumable, "") : Peek.hide(parent))
          : parent.found && e.description
          ? (containsMouse ? Hints.show(parent, e.description, e.name) : Hints.hide(parent))
          : Hints.hide(parent)
      }
      Component.onDestruction: Peek.hide(tile)
    }
  }

  // An achievement: what it takes, where it stands, what it unlocks.
  Component {
    id: achievementTile
    Rectangle {
      readonly property var e: parent.entry
      radius: Style.cornerRadius
      color: e.done ? Qt.tint(Colors.background, Util.alpha(Colors.accent, 0.12)) : Style.normalFill
      border.width: e.done ? Style.space(2) : Style.normalBorderWidth
      border.color: e.done ? Colors.accent : Style.normalBorderColor

      Column {
        anchors { fill: parent; margins: Style.spacing.lg }
        spacing: Style.spacing.xs
        Text {
          width: parent.width
          elide: Text.ElideRight
          text: (e.done ? "✓ " : "") + e.name
          color: e.done ? Colors.accent : Colors.foreground
          font.family: Style.font.family
          font.pixelSize: Style.font.body
          font.bold: true
        }
        Text {
          width: parent.width
          wrapMode: Text.WordWrap
          maximumLineCount: 2
          elide: Text.ElideRight
          text: e.description
          color: Colors.foreground
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
        }
        Text {
          width: parent.width
          elide: Text.ElideRight
          visible: text !== ""
          text: e.goal !== null && !e.done ? Labels.number(e.progress) + " / " + Labels.number(e.goal) : ""
          color: Colors.muted
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
        }
        Text {
          width: parent.width
          elide: Text.ElideRight
          visible: text !== ""
          text: e.unlocks ? I18n.tr("Unlocked: {name}", { name: e.unlocks })
            : e.unlocks_family ? I18n.tr("Unlocks a hidden {family}", { family: I18n.tr(e.unlocks_family) }) : ""
          color: Colors.urgent
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
        }
        Text {
          width: parent.width
          wrapMode: Text.WordWrap
          maximumLineCount: 2
          elide: Text.ElideRight
          text: e.quip
          color: Colors.muted
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
          font.italic: true
        }
      }
    }
  }
}
