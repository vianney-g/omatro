# Development

## Building

You need Rust and Qt 6: `qt6-base`, `qt6-declarative` and `qt6-shadertools` to build,
`qt6-multimedia` and `qt6-multimedia-ffmpeg` for the music (without them, the game is
silent).

```sh
make run       # release build, then run
make install   # install into ~/.local (binary, launcher entry, icon)
make test      # cargo test --workspace
make docs      # regenerate the docs/*.md that come from the engine
make bot ARGS="2000 1 --chaos"   # bot games: crashes, stuck games, invariants, stats
```

The engine alone needs no Qt: `cargo test -p omatro-engine`.

## Engine alone

```sh
cargo run -p omatro-engine   # reads JSON commands on stdin, see protocol.md
```

See [protocol.md](protocol.md) for the commands and responses.

## Debug mode

With `OMATRO_DEBUG=1`, the engine accepts `debug` commands, and the app maps them to
function keys:

| Key | Effect |
|---|---|
| F1 | Make every joker Welded, Worn and Leased |
| F2 | Add a random oligarchy card |
| F3 | Open a random pack (in the shop) |
| F4 | Switch this ante's boss to the next one |
| F5 | Win the blind in progress |
| F6 | +$100 |
| F7 | Jump to the boss of ante 8 |
| F8 | Raise every known hand type one level |
| F9 | Add a random joker, with a random edition |
| F10 | Add a random theme to the clipboard |
| F11 | Give the cards in hand random enhancements, seals and editions |
| F12 | Add a random command to the clipboard |

`OMATRO_JOKERS=uptime,fork` sets the jokers every new game starts with.
