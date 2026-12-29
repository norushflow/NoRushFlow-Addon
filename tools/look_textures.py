"""Draw the white alpha masks of the Forever look (Forever/Media/Look*.tga); the modules tint them.

Shapes and fades follow the approved draft of zentrale #42. Run again after a change: python3 tools/look_textures.py
"""
import math
from pathlib import Path

import beacon_textures as base

base.MEDIA = Path(__file__).resolve().parent.parent / "Forever" / "Media"


def ramp(stops, t):
    for (a, x), (b, y) in zip(stops, stops[1:]):
        if t <= b:
            return x + (y - x) * (t - a) / (b - a)
    return stops[-1][1]


def shade(x, y):
    # Behind a line of text: strongest at both ends, soft on every side. The tint carries the alpha.
    across = ramp([(0, 0), (.09, .93), (.52, .76), (.91, 1), (1, 0)], x / 256)
    return across * ramp([(0, 0), (.30, 1), (.71, 1), (1, 0)], y / 64)


def field(x, y):
    # One calm surface behind the whole group.
    across = ramp([(0, 0), (.07, 1), (.93, 1), (1, 0)], x / 256)
    return across * ramp([(0, 0), (.13, 1), (.87, 1), (1, 0)], y / 128)


def segment(x, y, a, b):
    (ax, ay), (bx, by) = a, b
    t = base.clamp(((x - ax) * (bx - ax) + (y - ay) * (by - ay)) / ((bx - ax) ** 2 + (by - ay) ** 2))
    return math.hypot(x - ax - t * (bx - ax), y - ay - t * (by - ay))


def strokes(width, *lines):
    # Lines in the 12 x 12 grid of the draft on a 64 pixel texture.
    def alpha(x, y):
        u, v = x * 12 / 64, y * 12 / 64
        d = min(segment(u, v, a, b) for line in lines for a, b in zip(line, line[1:]))
        return base.clamp((width / 2 - d) * 64 / 12 + .5)
    return alpha


def diamond(x, y):
    return base.clamp(29 - abs(x - 32) - abs(y - 32) + .5)


def cross(x, y):
    u, v = abs(x * 12 / 64 - 6), abs(y * 12 / 64 - 6)
    return base.clamp((max(min(1.4 - u, 5 - v), min(5 - u, 1.4 - v))) * 64 / 12 + .5)


SHIELD = [(6, 1), (10.5, 2.6), (10.5, 5.8), (10, 7.9), (8.6, 9.6), (6, 11), (3.4, 9.6), (2, 7.9), (1.5, 5.8), (1.5, 2.6), (6, 1)]
TURN = [(6 + 4.2 * math.cos(a / 100), 6.6 + 4.2 * math.sin(a / 100)) for a in range(20, 571, 25)]
# A padlock: closed, and with the shackle lifted and turned away.
LOCK = [(2.6, 5.6), (9.4, 5.6), (9.4, 10.8), (2.6, 10.8), (2.6, 5.6)]
KEYHOLE = [(6, 7.7), (6, 8.8)]


def shackle(x, y):
    arc = [(x + 2.1 * math.cos(a / 10), y - 2.1 * math.sin(a / 10)) for a in range(32)]
    return [(arc[0][0], 5.6)] + arc


def small(width, *lines, dots=()):
    # The same 12 x 12 grid on 32 pixels, for symbols that are shown at 16 to 19 units: hardly scaled, no steps.
    def alpha(x, y):
        u, v = x * 12 / 32, y * 12 / 32
        d = [segment(u, v, a, b) - width / 2 for line in lines for a, b in zip(line, line[1:])]
        d += [math.hypot(u - a, v - b) - r for a, b, r in dots]
        return base.clamp(-min(d) * 32 / 12 + .5)
    return alpha


def arc(x, y, r, start=0, stop=360, ry=None):
    n = 24
    return [(x + r * math.cos(math.radians(start + (stop - start) * i / n)),
             y + (ry or r) * math.sin(math.radians(start + (stop - start) * i / n))) for i in range(n + 1)]


BOOK = [(6, 3.1), (4.6, 2.1), (1.1, 2.1), (1.1, 9.3), (4.6, 9.3), (6, 10.3), (7.4, 9.3), (10.9, 9.3), (10.9, 2.1), (7.4, 2.1), (6, 3.1)]
STAR = [(6 + (5 if i % 2 == 0 else 2.2) * math.sin(math.pi * i / 5), 6.4 - (5 if i % 2 == 0 else 2.2) * math.cos(math.pi * i / 5)) for i in range(11)]
MICRO = {
    "Character": ([arc(6, 3.8, 2.3), arc(6, 11, 4.4, 180, 360, 3.6) + [(1.6, 11)]], ()),
    "Profession": ([[(1.8, 10.6), (6.9, 5.2)], [(4.9, 3.3), (6.8, 1.5), (10.6, 5.1), (8.8, 7), (4.9, 3.3)]], ()),
    "Book": ([BOOK, [(6, 3.1), (6, 10.3)]], ()),
    "Talent": ([arc(6, 2.4, 1.4), arc(2.5, 9.5, 1.4), arc(9.5, 9.5, 1.4), [(6, 3.8), (6, 5.9)], [(2.5, 8.1), (2.5, 5.9), (9.5, 5.9), (9.5, 8.1)]], ()),
    "Star": ([STAR], ()),
    "Legacy": ([SHIELD, [(3.9, 5.6), (5.5, 7.3), (8.2, 4.2)]], ()),
    "Quest": ([[(6, 1.4), (6, 7.3)]], ((6, 10.3, .95),)),
    "House": ([[(1.1, 6.3), (6, 1.6), (10.9, 6.3)], [(2.6, 5.2), (2.6, 10.6), (9.4, 10.6), (9.4, 5.2)], [(6, 10.6), (6, 7.6)]], ()),
    "Banner": ([[(2.8, 1.3), (9.2, 1.3), (9.2, 10.8), (6, 8.2), (2.8, 10.8), (2.8, 1.3)]], ()),
    "Eye": ([arc(6, 10.4, 6.5, 222, 318), arc(6, 1.6, 6.5, 42, 138)], ((6, 6, 1.6),)),
    "Horseshoe": ([[(1.6, 10.6), (3.4, 10.6), (2.3, 6.4)] + arc(6, 5.2, 3.9, 162, 378) + [(8.6, 10.6), (10.4, 10.6)]], ()),
    "Journal": ([[(2.3, 1.4), (9.7, 1.4), (9.7, 10.6), (2.3, 10.6), (2.3, 1.4)], [(4.4, 1.4), (4.4, 10.6)], [(6.3, 4.1), (7.9, 4.1)]], ()),
    "Help": ([arc(6, 3.9, 2.6, 190, 405) + [(6, 7.3), (6, 7.6)]], ((6, 10.4, .95),)),
    "Coin": ([arc(6, 6, 4.9), [(3.5, 4.2), (4.7, 8), (6, 4.9), (7.3, 8), (8.5, 4.2)]], ()),
}


def menu(x, y):
    # Ground of the menus with the dark edge of the minimap and the gold line of the windows on the left. Its colours are its own.
    if min(x, y, 32 - x, 32 - y) < 1:
        return (.027, .027, .020, .96)
    if x < 2:
        return (.36, .325, .225, .95)
    return (.071, .071, .055, .93)


def alarm(x, y):
    # Loss of control: a clear line at the panel, a short glow away from it, soft at both ends.
    across = ramp([(0, 0), (.16, 1), (.84, 1), (1, 0)], x / 256)
    return across * (1 if y >= 28 else ramp([(0, 0), (.2, 0), (.9, .6), (1, .6)], y / 32))


def band(x, y):
    return ramp([(0, 0), (.2, 1), (.8, 1), (1, 0)], x / 256)


def button(x, y):
    # A quiet button of the game menu: white edge over a faint white field, tinted by the module.
    return 1 if min(x, y, 32 - x, 32 - y) < 1 else .30


def painted(name, size, color):
    import struct
    pixels = bytearray(struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, size, size, 32, 0x28))
    for y in range(size):
        for x in range(size):
            r, g, b, a = (round(v * 255) for v in color(x + .5, y + .5))
            pixels += bytes((b, g, r, a))
    (base.MEDIA / name).write_bytes(bytes(pixels))


if __name__ == "__main__":
    base.save("LookShade.tga", 256, 64, shade)
    base.save("LookField.tga", 256, 128, field)
    base.save("LookDiamond.tga", 64, 64, diamond)
    base.save("LookCross.tga", 64, 64, cross)
    base.save("LookShield.tga", 64, 64, strokes(1.4, SHIELD, [(6, 2), (6, 10)]))
    base.save("LookClose.tga", 64, 64, strokes(1.4, [(2, 2), (10, 10)], [(2, 10), (10, 2)]))
    base.save("LookOpen.tga", 64, 64, strokes(1.6, [(3.5, 1.75), (8, 6), (3.5, 10.25)]))
    base.save("LookLock.tga", 64, 64, strokes(1.2, LOCK, KEYHOLE, shackle(6, 3.6) + [(3.9, 5.6)]))
    base.save("LookUnlock.tga", 64, 64, strokes(1.2, LOCK, KEYHOLE, shackle(9, 3.2)[1:] + [(6.9, 5.6)]))
    base.save("LookReload.tga", 64, 64, strokes(1.3, TURN, [(9.9, 1.3), (9.9, 4.3), (6.9, 4.3)]))
    base.save("LookSearch.tga", 32, 32, small(1.15, arc(4.9, 4.9, 3.5), [(7.5, 7.5), (10.9, 10.9)]))
    base.save("LookBox.tga", 32, 32, small(.8, [(1.8, 1.8), (10.2, 1.8), (10.2, 10.2), (1.8, 10.2), (1.8, 1.8)]))
    base.save("LookCheck.tga", 32, 32, small(1.5, [(3.4, 6.2), (5.3, 8.1), (8.7, 3.9)]))
    base.save("LookRing.tga", 32, 32, small(.8, arc(6, 6, 4.2)))
    base.save("LookDot.tga", 32, 32, small(0, dots=((6, 6, 2.2),)))
    base.save("LookRule.tga", 16, 64, lambda x, y: base.clamp(3 - abs(y - 32)))
    base.save("LookAlarm.tga", 256, 32, alarm)
    base.save("LookBand.tga", 256, 64, band)
    base.save("LookButton.tga", 32, 32, button)
    painted("LookMenu.tga", 32, menu)
    for name, (lines, dots) in MICRO.items():
        base.save(f"LookMicro{name}.tga", 32, 32, small(1.05, *lines, dots=dots))
