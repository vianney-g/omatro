#!/usr/bin/env python3
"""Tools for the drawings of art/vector/ (see art/README.md).

    art.py palette                              writes palette.hex and palette.png
    art.py preview ID... [-o FILE] [--themes a,b,c]   renders drawings on Omarchy themes

ID is a joker's id (vector/jokers/ID.svg), or FAMILY/ID for the others:
oligarchy/merger, bosses/paywall. A drawing uses the reference colours of
palette.hex only (Tokyo Night's), each standing for a palette letter
(build.rs, ART_PALETTE), i.e. a theme role, so that it follows every theme.
Needs Pillow and rsvg-convert.
"""
import argparse
import os
import re

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
LETTERS = ".kambwrgcpodlAWRGCPO"
ROLES = ["transparent", "foreground", "accent", "muted", "background", "warm",
         "urgent", "green", "cyan", "magenta", "orange", "ink (always dark)",
         "light (always light)", "accent shade", "warm shade", "urgent shade",
         "green shade", "cyan shade", "magenta shade", "orange shade"]
# How far a shade goes towards black (as VectorArt.qml).
SHADE = 0.35

# The reference theme, Tokyo Night, as theme.rs reads it.
REFERENCE = {
    "foreground": "#a9b1d6", "accent": "#7aa2f7", "muted": "#414868",
    "background": "#1a1b26", "warm": "#e0af68", "urgent": "#f7768e",
    "green": "#9ece6a", "cyan": "#449dab", "magenta": "#ad8ee6",
    "orange": "#eb927b",
}


def rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def mix(a, b, t):
    return tuple(round(x + (y - x) * t) for x, y in zip(a, b))


def colours(theme):
    """The colours of the palette (index 1 on) for a theme, as
    VectorArt.qml computes them."""
    c = {k: rgb(v) for k, v in theme.items()}
    base = [c[k] for k in ("foreground", "accent", "muted", "background", "warm",
                           "urgent", "green", "cyan", "magenta", "orange")]
    luma = lambda x: 0.299 * x[0] + 0.587 * x[1] + 0.114 * x[2]
    dark = luma(c["background"]) < luma(c["foreground"])
    darker, lighter = (c["background"], c["foreground"]) if dark else (c["foreground"], c["background"])
    fixed = [mix(darker, (0, 0, 0), 0.4), mix(lighter, (255, 255, 255), 0.4)]
    shades = [mix(c[k], (0, 0, 0), SHADE)
              for k in ("accent", "warm", "urgent", "green", "cyan", "magenta", "orange")]
    return base + fixed + shades


def omarchy_theme(name):
    """An installed Omarchy theme, read with theme.rs's fallbacks."""
    path = os.path.expanduser(f"~/.local/share/omarchy/themes/{name}/colors.toml")
    keys = {}
    for line in open(path):
        m = re.match(r'\s*([a-z0-9_]+)\s*=\s*"(#[0-9a-fA-F]{6})', line)
        if m:
            keys[m.group(1)] = m.group(2)
    get = lambda *names, default=None: next((keys[n] for n in names if n in keys), default)
    fg = get("foreground", "color7", default="#cccccc")
    yellow = get("yellow", "color3", default="#c8a050")
    return {
        "foreground": fg,
        "background": get("background", "color0", default="#101010"),
        "accent": get("accent", "color4", default="#cacccc"),
        "muted": get("muted", "color8", default=fg),
        "warm": yellow,
        "urgent": get("red", "color1", default="#a55555"),
        "green": get("green", "color2", default="#7a9a60"),
        "cyan": get("cyan", "color6", default="#5a9aa0"),
        "magenta": get("magenta", "color5", default="#9a6a9a"),
        "orange": get("orange", default=yellow),
    }


# ---------------------------------------------------------------- palette

def cmd_palette(_args):
    cols = colours(REFERENCE)
    with open(os.path.join(HERE, "palette.hex"), "w") as f:
        for c in cols:
            f.write("%02x%02x%02x\n" % c)
    img = Image.new("RGB", (len(cols), 1))
    for i, c in enumerate(cols):
        img.putpixel((i, 0), c)
    img.save(os.path.join(HERE, "palette.png"))
    for letter, role, c in zip(LETTERS[1:], ROLES[1:], cols):
        print(f"  {letter}  #%02x%02x%02x  {role}" % c)


# ---------------------------------------------------------------- vector

def vector_path(art_id):
    sub = art_id if "/" in art_id else f"jokers/{art_id}"
    return os.path.join(HERE, "vector", sub + ".svg")


def themed_svg(svg, cols):
    """The SVG with the reference colours (palette.hex) swapped for a theme's."""
    ref = [l.strip().lower() for l in open(os.path.join(HERE, "palette.hex")) if l.strip()]
    table = {h: "#%02x%02x%02x" % cols[i] for i, h in enumerate(ref)}
    return re.sub(r"#([0-9a-fA-F]{6})\b", lambda m: table.get(m.group(1).lower(), m.group(0)), svg)


def cmd_preview(args):
    import subprocess, io
    names = args.themes.split(",")
    themes = [colours(omarchy_theme(n)) for n in names]
    scale = args.scale
    tw = 72 * scale
    rows_h = []
    for i in args.ids:
        m = re.search(r'viewBox="0 0 (\d+) (\d+)"', open(vector_path(i)).read())
        rows_h.append(int(m.group(2)) + 8)
    img = Image.new("RGB", (tw * len(themes), sum(rows_h) * scale))
    for ti, cols in enumerate(themes):
        face = mix(cols[3], cols[1], 0.10)
        y0 = 0
        for ai, art_id in enumerate(args.ids):
            th = rows_h[ai] * scale
            svg = themed_svg(open(vector_path(art_id)).read(), cols)
            vb = re.search(r'viewBox="0 0 (\d+) (\d+)"', svg)
            w, h = int(vb.group(1)), int(vb.group(2))
            png = subprocess.run(["rsvg-convert", "-w", str(w * scale), "-h", str(h * scale)],
                                 input=svg.encode(), capture_output=True, check=True).stdout
            art = Image.open(io.BytesIO(png)).convert("RGBA")
            tile = Image.new("RGBA", (tw, th), face + (255,))
            tile.alpha_composite(art, ((tw - art.width) // 2, (th - art.height) // 2))
            img.paste(tile.convert("RGB"), (ti * tw, y0))
            y0 += th
    out = args.output or "/tmp/omatro-art.png"
    img.save(out)
    print(f"{out}: {', '.join(args.ids)} on {', '.join(names)}")


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = p.add_subparsers(dest="cmd", required=True)
    sub.add_parser("palette", help="write palette.hex and palette.png")
    v = sub.add_parser("preview", help="render drawings (art/vector) on Omarchy themes")
    v.add_argument("ids", nargs="+")
    v.add_argument("-o", "--output")
    v.add_argument("--themes", default="tokyo-night,catppuccin-latte,gruvbox,rose-pine")
    v.add_argument("--scale", type=int, default=4)
    args = p.parse_args()
    {"palette": cmd_palette, "preview": cmd_preview}[args.cmd](args)


if __name__ == "__main__":
    main()
