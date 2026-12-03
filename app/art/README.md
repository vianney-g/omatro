# Drawings

Every joker, boss, oligarchy card, command, pack and pull request pair has
a vector drawing, `vector/<family>/<id>.svg` (`vector/jokers/uptime.svg`,
`vector/bosses/paywall.svg`): 64 × 64 for a joker or a boss (characters),
64 × 40 for the others (framed at the top of their card). A pull request
pair's is named after its first; packs have one per kind, which `PackView`
stacks by size. `briefs.md` says what each one shows (proposed to the
maintainer first, as names are). Theme cards have pictures in their own
colours instead (below).

`build.rs` turns them into `Vector.js`, which `VectorArt.qml` (through
`JokerArt`) draws with Qt Quick Shapes in the theme's colours, so that
every drawing follows every Omarchy theme. Plain shapes only (`path`,
`circle`, `ellipse`, `rect`, `polygon`, with presentation attributes): no
groups, transforms, gradients nor styles.

## Palette

Draw with the reference colours of `palette.hex` only (Tokyo Night's, also
in `palette.png`): each stands for a letter, i.e. a theme role, so any SVG
viewer shows a drawing as the game does on Tokyo Night.

| Letter | Role | Reference |
|---|---|---|
| `.` | transparent | |
| `k` | foreground (text) | `#a9b1d6` |
| `a` | accent | `#7aa2f7` |
| `m` | muted | `#414868` |
| `b` | background | `#1a1b26` |
| `w` | warm (yellow) | `#e0af68` |
| `r` | urgent (red) | `#f7768e` |
| `g` | green | `#9ece6a` |
| `c` | cyan | `#449dab` |
| `p` | magenta | `#ad8ee6` |
| `o` | orange | `#eb927b` |
| `d` | ink: always dark, whatever the theme | `#101017` |
| `l` | light: always light, whatever the theme | `#cbd0e6` |
| `A` `W` `R` `G` `C` `P` `O` | dark shades of accent, warm, urgent, green, cyan, magenta, orange | 35% towards black |

`k`, `m` and `b` swap between dark and light themes (`b` turns light, `k`
dark): fine for flat parts, wrong for lighting. Give outlines and dark lines
`d`, highlights `l`, shading the capitals: they keep their sense on every
theme. A drawing's identity colour follows the theme (a duck in `w` is the
theme's yellow): check it on light and dark themes.

Each family has its colours: jokers any; bosses the colours of a threat
(`w`, `r`, `R`); oligarchy cards money and danger (`w`, `r`, `A`);
commands the terminal's (`a`, `g`, `A`; `r` only where the subject needs
red: flames, hearts); pull requests the accent and the warm (`A`, `a`,
`w`); each pack the colours of what it holds.

## Style

- One subject, centred, filling most of the frame, on a transparent
  background. A character's body is one connected silhouette, never parts
  floating apart; keep details simple and the shapes unambiguous.
- A fine ink (`d`) outline, about 1.6 units (thicker ones eat the details
  at card size), flat colours, one shade (the capitals) and a light (`l`)
  highlight; lines that stand alone on the card (webs, legs, motion lines)
  in the foreground (`k`), seen on every theme. Some drawings may go
  abstract (flat geometric shapes, as Omarchy's logo).
- Bosses are villains, funny but truly mean: frowns, glowing eyes, teeth.
- No text or letters (unreadable at this size), no real logos or brands, no
  real people.
- The humour of the name and quip, affectionate. Original: never Balatro's
  look, never "in the style of" anything.

Drawings are still images, never animated.

## Workflow

1. Draw the SVG from its brief (by hand or with a script), with the palette
   colours only.
2. Check: `python3 art.py preview <id>...` renders it on four Omarchy
   themes (`-o file`, `--themes a,b,c`); then in the game,
   `OMATRO_DEBUG=1 OMATRO_JOKERS=<id> make run`.

`python3 art.py palette` writes the palette files again, should the palette
change (keep `build.rs`, `VectorArt.qml` and `art.py` in step).

# Theme pictures

Each theme card has `themes/<id>.png` (the theme's id in the engine:
`matte_black`, `rose_pine`…): a 64 × 40 picture, the shape of a wallpaper,
in its own colours, never the current theme's (a Nord card stays Nord
blue). `build.rs` embeds them as they are; a theme card shows its picture
framed at its top, the collection's theme tiles beside the name.

They were made with Retro Diffusion from each theme's own wallpaper
(`~/.local/share/omarchy/themes/<theme>/backgrounds`):

| Theme | Wallpaper |
|---|---|
| Matte Black | `0-ship-at-sea` |
| Rosé Pine | `1-funky-shapes` |
| Ristretto | `1-color-curves` |
| Osaka Jade | the theme's background |
| Nord | `0-black-moon` |
| Everforest | `1-tree-tops` |
| Kanagawa | `1-kanagawa` |
| Catppuccin | `1-totoro` (a black cat, not the character) |
| Tokyo Night | `2-quattro` |
| Hackerman | `1-synth-scape` |
| Ethereal | `1-cosmic` |
| Flexoki Light | `1-orb` |
