# omatro

A Balatro-like card game for Omarchy: play poker hands to beat blinds, while jokers
multiply the score (chips × mult).

![A game of omatro: four enhanced cards scoring, the score on fire, five drawn jokers](docs/screenshot.png)

## Contents

- [Installation](#installation)
- [How a game goes](#how-a-game-goes)
- [Playing](#playing)
- [Under the hood](#under-the-hood)
- [Credits and license](#credits-and-license)

## Installation

### Arch Linux and Omarchy

Each [release](https://github.com/vianney-g/omatro/releases) comes with a pacman
package, which brings Qt 6 along:

```sh
curl -LO https://github.com/vianney-g/omatro/releases/download/v1.0.0/omatro-1.0.0-1-x86_64.pkg.tar.zst
sudo pacman -U omatro-1.0.0-1-x86_64.pkg.tar.zst
```

(The package isn't signed: pacman refuses it from a URL, but takes it as a file.)

Or build the package from the latest release's source, with pacman tracking it:

```sh
git clone https://github.com/vianney-g/omatro && cd omatro/pkgbuild && makepkg -si
```

### Other distributions

Each release comes with a Flatpak bundle (`omatro-x86_64.flatpak`), which brings
its own Qt. It is not on Flathub, but runs on the KDE runtime that Flathub
provides. With Flatpak installed (Ubuntu: `sudo apt install flatpak`):

```sh
flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
curl -LO https://github.com/vianney-g/omatro/releases/latest/download/omatro-x86_64.flatpak
flatpak install --user omatro-x86_64.flatpak
flatpak run io.github.vianney_g.omatro   # or from the application menu
```

The game doesn't update itself: for a new version, download the bundle again and
run `flatpak install --user --reinstall omatro-x86_64.flatpak` (the game in
progress and the profile stay, in `~/.var/app/io.github.vianney_g.omatro/`).
`flatpak uninstall --user io.github.vianney_g.omatro` removes it.

On Omarchy, the Flatpak follows the theme too, but keeps the default corners
(Hyprland's rounding can't be read from its sandbox): prefer the pacman package
there.

Releases also hold a plain archive (binary, launcher entry, icon). It needs Qt 6
installed.

### From source

You need Rust and Qt 6 (the full list is in [docs/development.md](docs/development.md)).

```sh
make install   # build and install into ~/.local (binary, launcher entry, icon)
omatro
make run       # or build and run without installing
```

`omatro --version` tells which version is installed.

## How a game goes

### Blinds

The game is played in antes of three blinds: small, big and boss.

- Each blind asks for a score within 4 hands and 3 discards.
- The target is the ante's base score (300, 800, 2,000, 5,000, 11,000, 20,000, 35,000,
  50,000) × 1, 1.5 or 2.
- You may skip the small and big blinds, for the badge each one shows
  ([docs/tags.md](docs/tags.md)): money, free jokers or packs, editions, levels…
- Each ante's boss ([docs/bosses.md](docs/bosses.md)) has an effect, announced before
  the blind: cards that don't score, cards dealt face down, hands it refuses, a bigger
  target…
- Beating the boss of ante 8 wins the game. You may then go on in endless mode, where
  targets explode, until ante 39 (sooner at higher levels): its targets are past the
  largest number the game can count, and the game is finished.

### Hands and cards

- Each poker hand type has a level, which raises its chips and mult
  ([docs/hands.md](docs/hands.md)). Three secret hands need duplicate cards.
- Your deck lasts the whole game: played and discarded cards come back after each blind.
- Cards may carry an enhancement, a seal and an edition
  ([docs/modifiers.md](docs/modifiers.md)); hover a card to read them.

### Jokers

Jokers multiply the score, and trigger left to right, so their order matters.

- You start with $4 and no jokers, and have 5 slots.
- They are listed in [docs/jokers.md](docs/jokers.md) and
  [docs/editions.md](docs/editions.md).
- Sold, a joker brings back half its price.

### Consumables

They wait in the clipboard (2 slots) until you apply them, at any time.

- **Themes** ([docs/themes.md](docs/themes.md)) level up a hand type.
- **Commands** ([docs/commands.md](docs/commands.md)) change the selected cards, make
  money or create things. Those that change cards are applied during a blind.
- **Oligarchy cards** ([docs/oligarchy.md](docs/oligarchy.md)): elite capital, public
  code. Powerful, at a price. They only come from oligarchy packs and a few jokers;
  Aspiring Billionaire is the only way to a legendary joker.

### Money and the shop

A won blind pays:

- $3, $4 or $5, depending on the blind,
- plus $1 per unplayed hand,
- plus $1 of interest per $5 held ($5 at most).

After cashing out, the shop offers:

- **2 cards.** Each slot holds a theme or a command ($3, 1 chance in 7 each), or a joker
  you don't own yet. A joker's rarity is drawn for each slot (core 70%, extra 25%,
  AUR 5%), and it sometimes has an edition.
- **2 packs** ([docs/packs.md](docs/packs.md)), opened on the spot: coreutils
  (commands), base16 (themes), base-devel (cards), jokers-git (jokers) and oligarchy,
  in normal, `-full` and `-meta` sizes. The first shop of a game always sells a
  jokers-git pack.
- **A pull request** each ante ([docs/vouchers.md](docs/vouchers.md)): a permanent
  upgrade for $10, such as more slots, discounts, hands, discards or interest.
- **A reroll**, for $5, then $1 more each time.

## Playing

### New game

A new game starts by picking a deck, the machine you play on
([docs/decks.md](docs/decks.md)), in a carousel (←/→): more hands or discards, money,
slots, a deck without face cards, starting pull requests… The last one picked is
remembered.

- **Difficulty:** each deck is played at one of eight levels, from Daily Commute to
  Hypercar, each adding its rule to those below it
  ([docs/stakes.md](docs/stakes.md)). A deck starts at the first level; winning
  unlocks the next one.
- **Seed:** each game has a seed, a code of letters and digits that deals it again card
  for card. Fastfetch (I) and the game over screen show it, with a button (or Ctrl+C)
  to copy it. Type one in on the new game screen (S) to replay a game or play a
  friend's. A game on a chosen seed counts for no achievement, stat nor history.

### Keys

The main ones: 1 to 9 and 0 choose cards, Enter plays, D discards, Ctrl+N starts a new
game, and O opens the settings, which list every key. The full list, by screen, is in
[docs/keys.md](docs/keys.md).

### Settings, language, sound

- The game speaks English and French: the system's language by default, L (or the
  settings) to switch. Card names and quips stay in English.
- The music is lofi, from the maintainer: instrumentals during blinds, songs (with
  lyrics, and jokes) everywhere else. M switches it on and off.
- Sound effects (cards, chips climbing a scale, the PC speaker's beeps…): Shift+M.
- The settings (O) also set the volumes, the speed of the animations (×1, ×2, ×4) and
  the theme.
- The first game is guided: a few bubbles point at what to look at as the game gets
  there (Enter or a click when read, Escape to skip). The settings show the guide again.

### Themes

The game follows the active Omarchy theme and reloads it as soon as it changes.
Elsewhere, it wears Tokyo Night, Omarchy's default.

![The game following the Omarchy theme as it changes, through eleven themes](docs/themes.gif)

The settings (T) can force one of the themes it comes with:

- six of Omarchy's: Tokyo Night, Catppuccin, Gruvbox, Nord, Rosé Pine and Catppuccin
  Latte (the colours come from Omarchy, MIT);
- Okabe Night, for colorblind players: built on the Okabe-Ito palette, it gives each
  suit its own colour, told apart with every kind of colour blindness.

### Saves

- The game in progress is saved after every move, in `~/.local/state/omatro/save.json`
  (`$XDG_STATE_HOME` if set). Quit whenever you like: the next start offers to resume.
- A lost or finished game is removed.
- Updates keep both the game in progress and the profile.
- A file the game can't read is set aside (`save.json.<seconds>.bak`), never deleted.

### Collection, achievements, stats

The collection (C, in game or on the new game screen) lists every joker, deck,
consumable, pull request, badge, boss, package, modifier and hand type. Each one shows
up once you have obtained it in a game. It also holds:

- **Achievements** ([docs/achievements.md](docs/achievements.md)), some of which unlock
  hidden jokers and a hidden deck, absent from games before.
- **Stats:** games won, lost and abandoned, win streak, best ante and hand, games per
  deck, hand types played.
- **History** of the last 50 games: how each one ended, deck, level, ante, best hand,
  jokers held.

A few rules:

- A game left for a new one after its first hand counts as abandoned.
- A won game going on in endless mode stays one won game.
- Games with a debug cheat, or on a chosen seed, fill the collection but unlock no
  achievement and count in neither the stats nor the history.

The profile is kept in `~/.local/state/omatro/profile.json`.

## Under the hood

A standalone Qt Quick application, like omawrite or omacut, but written in Rust (Qt
binding with [cxx-qt](https://github.com/KDAB/cxx-qt)).

- `engine/`: the rules, scoring, jokers and shop, with no Qt dependency. Its
  `omatro-engine` binary speaks a JSON protocol on stdin/stdout.
- `app/`: the application. The QML is embedded in the binary, and calls the engine
  directly, with the same protocol.
- `pkgbuild/`: launcher entry and icon.

More:

- [docs/protocol.md](docs/protocol.md): the JSON commands and responses.
- [docs/development.md](docs/development.md): building, tests, bot games, debug keys.
- `docs/*.md`: the content references (jokers, bosses, themes…), generated from the
  engine code by `make docs`.

## Credits and license

A personal project, unaffiliated with Balatro: the mechanics are borrowed, but not the
name, the artwork, the text or the code. The content is themed around Omarchy, Arch and
Hyprland, with affectionate jokes about DHH; it is unaffiliated with them too. Names of
real people, products and companies belong to their owners; they appear as affectionate
parody.

The jokes are a tribute, and so is this game:

- it owes its playground to [DHH](https://github.com/dhh), whose Omarchy makes a Linux
  desktop a joy to tinker with;
- it owes much of its spirit to [ThePrimeagen](https://github.com/ThePrimeagen), whose
  enthusiasm keeps making programmers want to get better at their craft, blazingly
  fast.

Thanks to both for the work they share.

Licenses:

- The code and the music (`app/music`, made by the maintainer with Suno) are under the
  MIT license (see [LICENSE](LICENSE)). The license does not cover the names and
  trademarks the game mentions.
- The sound effects (`app/sounds`) come from [Kenney](https://kenney.nl)'s packs (CC0),
  or are synthesized by `app/sounds/synth.py` (MIT, like the code).
