#!/usr/bin/env -S uv run --script
# /// script
# dependencies = ["fonttools", "skia-pathops"]
# ///
"""Writes OmatroSuits.otf, a font of four glyphs: the suits as the game draws
them, hearts and clubs filled, diamonds and spades hollow, so that each pair
of a colour has a filled one and a hollow one. The app's texts ask for it
first (Style.font.family), and Qt takes every other character from the
theme's font (src/fonts.h), so that suits look the same in every font.

    uv run app/fonts/suits.py
"""
import os

import pathops
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.t2CharStringPen import T2CharStringPen
from fontTools.svgLib.path import parse_path

HERE = os.path.dirname(os.path.abspath(__file__))
FAMILY = "Omatro Suits"

UPM = 1000
ADVANCE = 800     # a little wider than a monospace letter (600)
SIZE = 760        # the shapes' 100 × 100 box, in font units
CENTRE = 365      # height of the box's middle: half a capital's
OUTLINE = 80      # width of a hollow suit's outline, in font units

K = 0.5523  # control points of a quarter circle


def circle(cx, cy, r):
    k = K * r
    return (f"M{cx},{cy - r} C{cx + k},{cy - r} {cx + r},{cy - k} {cx + r},{cy} "
            f"C{cx + r},{cy + k} {cx + k},{cy + r} {cx},{cy + r} "
            f"C{cx - k},{cy + r} {cx - r},{cy + k} {cx - r},{cy} "
            f"C{cx - r},{cy - k} {cx - k},{cy - r} {cx},{cy - r} Z")


# On a 100 × 100 box, y downwards (as SVG).
SHAPES = {
    "hearts": ("♥", False, [
        "M50,92 C35,78 5,58 5,32 C5,16 17,6 30,6 C40,6 47,12 50,20 "
        "C53,12 60,6 70,6 C83,6 95,16 95,32 C95,58 65,78 50,92 Z"]),
    "diamonds": ("♦", True, [
        "M50,3 C60,22 72,36 87,50 C72,64 60,78 50,97 C40,78 28,64 13,50 C28,36 40,22 50,3 Z"]),
    "clubs": ("♣", False, [
        circle(50, 28, 21), circle(27, 58, 21), circle(73, 58, 21), circle(50, 52, 14),
        "M46,60 C46,78 42,88 33,96 L67,96 C58,88 54,78 54,60 Z"]),
    "spades": ("♠", True, [
        "M50,4 C35,22 6,40 6,62 C6,76 16,85 28,85 C37,85 44,80 47,73 "
        "C46,83 42,90 33,96 L67,96 C58,90 54,83 53,73 C56,80 63,85 72,85 "
        "C84,85 94,76 94,62 C94,40 65,22 50,4 Z"]),
}


class Transform:
    """A pen that moves the 100 × 100 box (y down) to font units (y up)."""

    def __init__(self, pen):
        self.pen = pen
        self.k = SIZE / 100
        self.dx = (ADVANCE - SIZE) / 2

    def p(self, pt):
        return (round(self.dx + pt[0] * self.k, 2), round(CENTRE + (50 - pt[1]) * self.k, 2))

    def moveTo(self, pt): self.pen.moveTo(self.p(pt))
    def lineTo(self, pt): self.pen.lineTo(self.p(pt))
    def curveTo(self, *pts): self.pen.curveTo(*map(self.p, pts))
    def qCurveTo(self, *pts): self.pen.qCurveTo(*map(self.p, pts))
    def closePath(self): self.pen.closePath()
    def endPath(self): self.pen.endPath()


def outline(paths, hollow):
    """The glyph's outline: the union of the parts, or for a hollow suit what
    remains of it once its inside, OUTLINE away from the edge, is cut out."""
    shape = pathops.Path()
    for d in paths:
        part = pathops.Path()
        parse_path(d, Transform(part.getPen()))
        shape = pathops.op(shape, part, pathops.PathOp.UNION)
    if hollow:
        edge = pathops.Path(shape)
        edge.stroke(2 * OUTLINE, pathops.LineCap.BUTT_CAP, pathops.LineJoin.ROUND_JOIN, 4)
        edge.convertConicsToQuads()
        inside = pathops.op(shape, edge, pathops.PathOp.DIFFERENCE)
        shape = pathops.op(shape, inside, pathops.PathOp.DIFFERENCE)
    return shape


def main():
    # Nothing but the suits: every other character, spaces included, comes
    # from the theme's font.
    order = [".notdef"] + list(SHAPES)
    cmap = {}
    charstrings = {".notdef": T2CharStringPen(ADVANCE, None).getCharString()}
    for name, (char, hollow, paths) in SHAPES.items():
        cmap[ord(char)] = name
        pen = T2CharStringPen(ADVANCE, None)
        outline(paths, hollow).draw(pen)
        charstrings[name] = pen.getCharString()

    fb = FontBuilder(UPM, isTTF=False)
    fb.setupGlyphOrder(order)
    fb.setupCharacterMap(cmap)
    fb.setupCFF(FAMILY.replace(" ", ""), {"FullName": FAMILY}, charstrings, {})
    fb.setupHorizontalMetrics({name: (ADVANCE, 0) for name in order})
    fb.setupHorizontalHeader(ascent=1020, descent=-300)
    fb.setupNameTable({"familyName": FAMILY, "styleName": "Regular"})
    fb.setupOS2(sTypoAscender=1020, sTypoDescender=-300, usWinAscent=1020, usWinDescent=300)
    fb.setupPost()
    fb.font["head"].fontRevision = 1.0
    # The bounding boxes, from the outlines.
    fb.font["CFF "].cff.topDictIndex[0].FontBBox = [0, 0, ADVANCE, 1000]
    fb.save(os.path.join(HERE, "OmatroSuits.otf"))


if __name__ == "__main__":
    main()
