# Protocol

The engine speaks JSON: one command per line on standard input, one response per line
on standard output. The app uses the same protocol, through `Engine.handle(json)`.

```sh
printf '%s\n' '{"cmd":"new_game","seed":42}' '{"cmd":"play","cards":[0,1]}' | cargo run -q -p omatro-engine
```

## Commands

| Command | Effect |
|---|---|
| `{"cmd":"new_game","seed":42,"jokers":["dotfiles"],"deck":"thinkpad","stake":"quattro"}` | New game (`seed`, `jokers`, `deck` and `stake` optional; a level the deck hasn't unlocked is refused). `"seed_code":"J6QCWLJK"` instead of `seed` is a seed the player chose (as the state's `seed_code`, any case): the game counts for no achievement, stat nor history |
| `{"cmd":"decks"}` | Lists the decks a new game may start with |
| `{"cmd":"glossary"}` | Lists the terms card texts mention, with what they mean |
| `{"cmd":"collection"}` | The collection, the achievements, the stats and the history, as the profile has them (the app only) |
| `{"cmd":"language","lang":"fr"}` | Sets the language of the responses (`en`, `fr`) and returns the catalog |
| `{"cmd":"saved_game"}` | Tells whether a saved game can be resumed (the app only) |
| `{"cmd":"resume"}` | Resumes the saved game |
| `{"cmd":"state"}` | Returns the state |
| `{"cmd":"select_blind"}` | Plays the blind on offer: deals a hand |
| `{"cmd":"skip_blind"}` | Skips the blind on offer (not the boss) |
| `{"cmd":"play","cards":[0,2,3]}` | Plays 1 to 5 cards (indices into the hand) |
| `{"cmd":"discard","cards":[1]}` | Discards 1 to 5 cards |
| `{"cmd":"preview","cards":[0,2]}` | Hand the selection would make, without playing it |
| `{"cmd":"cash_out"}` | Cashes out a won blind's reward and opens the shop |
| `{"cmd":"buy","offer":0}` | Buys a shop offer |
| `{"cmd":"buy_and_use","offer":0}` | Buys a theme or command of the shop and uses it at once (not those that need cards in hand) |
| `{"cmd":"sell","joker":0}` | Sells a joker (at any time, until the game is lost) |
| `{"cmd":"move_joker","from":0,"to":2}` | Moves a joker within the row |
| `{"cmd":"move_card","from":7,"to":0}` | Moves a card of the hand (the hand then keeps this order) |
| `{"cmd":"sort_hand","by":"suit"}` | Sorts the hand by `rank` or `suit`, and new hands from now on |
| `{"cmd":"buy_pack","pack":0}` | Buys a pack of the shop and opens it |
| `{"cmd":"pick","choice":0,"cards":[1]}` | Takes a card of the open pack (`cards`: the drawn hand's cards a command changes) |
| `{"cmd":"skip_pack"}` | Leaves the open pack |
| `{"cmd":"buy_voucher","index":0}` | Merges a pull request for sale (in the shop) |
| `{"cmd":"reroll_boss"}` | Draws another boss for the ante (Change Request, before the blind) |
| `{"cmd":"use_consumable","index":0,"cards":[1,3]}` | Uses a consumable of the clipboard (any time but after a loss); `cards`: the hand cards a command changes |
| `{"cmd":"sell_consumable","index":0}` | Sells a consumable of the clipboard |
| `{"cmd":"reroll"}` | Rerolls the shop offers |
| `{"cmd":"next_blind"}` | Leaves the shop for the choice of the next blind |
| `{"cmd":"debug","money":50,"jokers":["hotwire"],"edition":"blur","ante":8,"blind":"boss","win":true,"level_up":["pair"],"random_joker":true,"random_theme":true,"enhance_hand":true,"random_command":true,"random_pack":true,"random_oligarchy":true,"boss":"burnout","next_boss":true,"vouchers":["overtime"],"tags":["build_passing"]}` | Testing shortcuts, all fields optional; only with `OMATRO_DEBUG=1` |

## Responses


- `{"event":"state","state":{…}}`: game state: `seed`, `seed_code` (the seed as shown
  to the player, in base 36), `seeded` (the player chose it), `run_deck` (the deck picked, or `null`), `ante`, `blind` (`small` / `big` /
  `boss`), the ante's three `blinds` (name, the boss's `description`, target, reward,
  `status`, and the `tag` skipping it gives), the ante's `boss` and `boss_active`, `target`, `score`,
  hands and discards left (in the `pack` phase, the hand is the one a coreutils pack
  drew; `face_down`, `debuffed` and `forced` follow the hand's cards), `remaining` (cards left to draw, or the whole deck between
  blinds), `deck` (the whole deck, sorted the same way), `deck_size`, `sort_by` (`rank` or `suit`), `hands` (each hand type's `level`, `chips`, `mult` and `played`
  count; secret hands only once played), `phase` = `blind_select` / `playing` / `won` / `shop` /
  `pack` / `lost` / `finished` (endless mode reached targets past the largest number), `victory` (the winning ante's boss was just beaten), hand, `hand_size`,
  jokers (`id`, `name`, `description`, `quip`, `rarity`, `edition`, `price`,
  `sell_value`, `bonus` for what a growing joker gives now, `current` for what a Fork
  copies), `max_jokers`, `jokers_hidden`, `disabled_joker`, `vouchers` merged, `vouchers_for_sale` (in
  the shop; `follows` names the pull request a second one of its pair follows up), `tags` (badges won, waiting; a blind's `tag` too, with `current` for what it would give now), `boss_reroll_cost` (when Change Request allows it now), `modifiers` (names and effects of every enhancement, seal and
  edition), `consumables` (`kind` = `theme` / `command` / `oligarchy`, `id`, `name`,
  `description`, `quip`, `price`, `sell_value`, `min_cards` / `max_cards` to select,
  `needs_hand` when it works on the cards in hand, `transparent` when it takes no slot,
  `current` for what it would do now: a theme's next level, money, what Up Arrow recalls), `consumable_slots`, `unique_themes`, `money` (below $0 with Cloud Credits, down to `-credit`),
  `reward` in the `won` phase (with `cards` for Enterprise cards held, `discards` for
  the Raspberry Pi's unused discards, and `notes` such
  as "Beta Release broke."), `shop` offers
  (jokers, consumables or `{"kind":"card","card":…,"price":n}`, told apart by `kind`), `packs` for sale, and `opened`: the
  pack being opened (`name`, `description`, `picks_left`, `with_hand`, and its
  `choices`: consumables, jokers or `{"kind":"card","card":…}`) and `reroll_cost` in the shop. Scores and
  targets are floats; an infinite target (from ante 39) is `null`.
- `{"event":"scored","score":{…},"state":{…}}` after `play`: played cards, recognized
  hand and its `hand_name` and `hand_level`, scoring cards, base chips and mult, then `steps` (each
  trigger, with chips and mult afterwards) to animate the calculation, and the `total`.
  A step's `source` is a played `card`, a `held` card or a `joker` (a held card's
  step names in `by` the joker its effect comes from, if any); its `effect` is
  `{"chips":n}`, `{"mult":n}`, `{"x_mult":n}`, `{"money":n}`, `"again"` (a retrigger) or
  `"debuffed"` (the boss keeps the card from scoring) or `"balance"` (a `deck` source:
  Hyprland Dwindle evens out chips and mult).
  `money` is what the hand earned, `notes` what happened to the jokers.
- `{"event":"preview","cards":[…],"hand":"pair","hand_name":"Pair","hand_level":1,"scoring":[…],"base_chips":10,"base_mult":2.0}`
  (`hand` is `null` when nothing is chosen, `scoring` holds hand indices), with
  `bonuses`: each joker's badge if this hand were played, and `warning`: why the
  boss would refuse the hand (`null` otherwise; a refused hand scores nothing).
- `{"event":"decks","decks":[…]}` after `decks`: each deck's `id`, `name`,
  `description` and `quip`; a hidden deck not unlocked yet has the `achievement` it
  waits for and its `condition` (otherwise `null`), and `new_game` refuses it; its
  `best_stake` (highest level won, or `null`) and `top_stake` (highest level it may
  be played at). Then the `stakes`: each level's `id`, `level`, `name`,
  `description`, `quip` and `rules` (what applies at it). The state's `stake` is the
  game's level, in the same form; jokers carry their `stickers` (`id`, `name`,
  `description`, and a Worn joker's `blinds_left`).
- `{"event":"collection","collection":{…}}` after `collection`: `found` and `total`,
  the `families` (each with its `id`, `name`, `found`, `total` and `items`: `id`,
  `state` (`found`, `unknown`, or `locked` until an achievement), `secret`, and once
  found `name`, `description`, `quip` and a joker's `rarity` and `rarity_name`; a locked item's
  `achievement` and `condition`), then the `achievements` (`id`, `name`,
  `description`, `quip`, `done`, `progress` and `goal` for counting ones, `unlocks`
  once done or `unlocks_family` before), the `stats` (`games`, `won`, `lost`,
  `abandoned`, `streak`, `best_streak`, `best_ante`, `best_hand`, `blinds_won`,
  `hands_played`, `jokers_sold`, `decks`: `deck` (null for the plain deck), `games`,
  `won`, `best_ante`, `best_stake`; `hands`: `kind`, `hand_name`, `played`) and the
  `history`, the last game first (`ended` in seconds since 1970, `seed`, `seed_code`, `deck`,
  `stake`, `outcome`: `won`, `lost` or `abandoned`, `ante`, `boss` that ended it,
  `best_hand`, `hand_name` played most, `jokers`).
- Any response may carry `news`: what the profile just gained, each with its `kind`
  (`found`, `achievement`, or `unlocked` for a hidden item), `name` and `text` (the
  item's family, or what the achievement took).
- Any response may carry `card_changes`: the cards a command, a joker or a boss
  destroyed, changed or added, each with its `change` (`destroyed`, `changed`,
  `added`, or `discarded` when The OOM Killer throws it out of the hand), the `card`
  as it is now (as it was, once destroyed) and, for a copy, the id of the card it
  copies (`from`). Cards drawn, played or discarded by the player are not changes.
- Any response may carry `joker_exits`: the jokers that left the row other than
  by a sale, in order, each with its `index` in the row as it left (those gone
  before it already out), its `joker` id, `why` (`eaten` by rm -rf node_modules,
  `wiped` by Distro Hopping, `broke` at the end of a blind, `restored` for Btrfs
  Snapshot saving a blind) and, for the first two, `by`: the place of the joker
  that did it, at that moment.
- `{"event":"glossary","terms":[…]}` after `glossary`: each term's `name`, `kind`
  (`edition`, `pull request`, `joker · AUR`…) and `description` (empty for hand
  types, listed only so that a shorter name never matches inside them).
- `{"event":"saved_game","state":{…},"problem":null}` after `saved_game`: the saved
  game's state (`null` without one), or the `problem` that keeps it from being resumed.
- `{"event":"language","lang":"fr","table":{…},"languages":[…]}` after `language`: the
  catalog (English text → translation, `{name}` slots in templates) for the
  interface's own text, and the languages to choose from.
- `{"event":"error","message":"…"}`.

## Cards

The hand is always sorted by descending rank. Cards are written `{"rank":14,"suit":"spades","id":51,"enhancement":"daemon","seal":"retry","edition":null,"bonus_chips":5}`
(rank 2 to 14: 11 jack, 12 queen, 13 king, 14 ace; `id` tells apart the cards of the
deck; `enhancement`, `seal` and `edition` are ids or `null`, `bonus_chips` what the card
gained).
