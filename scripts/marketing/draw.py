"""Draws the icon and thumbnail concepts as SVG files in assets/marketing. Run: python scripts/marketing/draw.py"""

import math
import pathlib
import random

OUT = pathlib.Path(__file__).resolve().parents[2] / "assets" / "marketing"
ORANGE, ORANGE_D, TEAL, TEAL_D, SLATE, SLATE_D = "#F28C38", "#C9661B", "#2FB5A8", "#1F8279", "#46525E", "#2B333C"
STEEL, STEEL_L, CREAM, LAMP, CRYSTAL = "#7F8E9B", "#B4C1CB", "#FFF4DC", "#FFD98A", "#5FF2E3"
GRASS, GRASS_D, DIRT, DIRT_D, CLAY, CLAY_D, STONE, STONE_D = (
    "#78C257", "#4F9A3E", "#8A5A34", "#6E4526", "#B8643C", "#96502F", "#6F7F95", "#566479")


def rect(x, y, w, h, fill, r=0, extra=""):
    return f'<rect x="{x:.1f}" y="{y:.1f}" width="{w:.1f}" height="{h:.1f}" rx="{r}" fill="{fill}" {extra}/>'


def poly(points, fill, extra=""):
    return f'<polygon points="{" ".join(f"{x:.1f},{y:.1f}" for x, y in points)}" fill="{fill}" {extra}/>'


def circle(x, y, r, fill, extra=""):
    return f'<circle cx="{x:.1f}" cy="{y:.1f}" r="{r:.1f}" fill="{fill}" {extra}/>'


def group(content, transform):
    return f'<g transform="{transform}">{"".join(content)}</g>'


def glow(x, y, r, name="lamp"):
    return circle(x, y, r, f"url(#{name})")


def ngon(x, y, r, n, fill, turn=0.0, extra=""):
    return poly([(x + r * math.cos(turn + i * 2 * math.pi / n), y + r * math.sin(turn + i * 2 * math.pi / n))
                 for i in range(n)], fill, extra)


def document(w, h, body):
    def radial(name, color):
        return (f'<radialGradient id="{name}"><stop offset="0" stop-color="{color}" stop-opacity=".85"/>'
                f'<stop offset="1" stop-color="{color}" stop-opacity="0"/></radialGradient>')

    def linear(name, top, bottom):
        return (f'<linearGradient id="{name}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{top}"/>'
                f'<stop offset="1" stop-color="{bottom}"/></linearGradient>')

    defs = (radial("lamp", LAMP) + radial("crystal", CRYSTAL) + radial("flash", "#FFFFFF")
            + linear("storm", "#2C2A57", "#7A6CB0") + linear("day", "#4FB4F0", "#C9ECFF")
            + linear("water", "#54C3EE", "#1C6FB5") + linear("dark", "#3B2A3F", "#191826"))
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w} {h}" width="{w}" height="{h}">'
            f'<defs>{defs}</defs>{"".join(body)}</svg>')


def blocks(x, y, cols, rows, size, light, dark, rng, skip=lambda c, r: False):
    """A wall of dug blocks, each a little lighter or darker, as in the game."""
    out = []
    for r in range(rows):
        for c in range(cols):
            if skip(c, r):
                continue
            left, top = x + c * size, y + r * size
            out.append(rect(left, top, size + 0.6, size + 0.6, dark))
            out.append(rect(left + 2, top + 2, size - 5, size - 5, light, size * 0.07,
                            f'opacity="{rng.choice([0.72, 0.82, 0.92, 1])}"'))
    return out


def cloud(x, y, s, fill):
    return group([circle(-70, 10, 48, fill), circle(0, -18, 70, fill), circle(75, 8, 52, fill),
                  rect(-110, 5, 230, 52, fill, 26)], f"translate({x},{y}) scale({s})")


def bolt(x, y, s):
    return group([poly([(30, -150), (-52, 18), (-4, 18), (-40, 150), (62, -32), (10, -32), (56, -150)], "#FFF3A6",
                       'stroke="#FFFFFF" stroke-width="7" stroke-linejoin="round"')], f"translate({x},{y}) scale({s})")


def wheel(x, y, r):
    out = [f'<circle cx="{x}" cy="{y}" r="{r}" fill="none" stroke="{ORANGE_D}" stroke-width="{r*.36}"/>',
           f'<circle cx="{x}" cy="{y - r*.05}" r="{r}" fill="none" stroke="{ORANGE}" stroke-width="{r*.24}"/>']
    for i in range(3):
        a = math.pi / 6 + i * math.pi * 2 / 3
        out.append(f'<line x1="{x}" y1="{y}" x2="{x + r*math.cos(a):.1f}" y2="{y + r*math.sin(a):.1f}" '
                   f'stroke="{ORANGE}" stroke-width="{r*.24}" stroke-linecap="round"/>')
    return out + [circle(x, y, r * .3, ORANGE_D), circle(x, y - r * .04, r * .2, LAMP)]


def hatch(x, y, r):
    """The round vault door, seen from the front."""
    out = [ngon(x, y + r * .06, r * 1.18, 12, SLATE_D, math.pi / 12), ngon(x, y, r * 1.14, 12, SLATE, math.pi / 12)]
    for i in range(12):
        a = i * math.pi / 6
        out.append(circle(x + r * 1.0 * math.cos(a), y + r * 1.0 * math.sin(a), r * .05, LAMP))
    out += [circle(x, y, r * .88, TEAL_D), circle(x, y - r * .03, r * .82, TEAL),
            rect(x - r * .72, y - r * .11, r * 1.44, r * .22, TEAL_D, r * .06),
            rect(x - r * .11, y - r * .72, r * .22, r * 1.44, TEAL_D, r * .06)]
    return out + wheel(x, y, r * .4)


def person(x, y, s, shirt=ORANGE, flip=1, shovel=False, wave=False, mood="smile"):
    """A blocky builder with a hard hat. x, y is between the feet."""
    skin = "#F2C08C"
    body = [rect(-34, -72, 30, 72, "#39536E", 5), rect(4, -72, 30, 72, "#39536E", 5),
            rect(-38, -14, 36, 16, SLATE_D, 5), rect(2, -14, 36, 16, SLATE_D, 5)]
    if wave:
        body.append(group([rect(-13, -78, 26, 82, skin, 9), rect(-14, -34, 28, 40, shirt, 8)], "translate(48,-142) rotate(24)"))
    body += [rect(-40, -156, 80, 88, shirt, 9), rect(-40, -112, 80, 13, CREAM, 0, 'opacity=".85"')]
    if shovel:
        body.append(group([rect(-6, -130, 12, 172, "#8A5A34", 5), rect(-22, -142, 44, 16, SLATE, 6),
                           poly([(-27, 34), (27, 34), (27, 78), (0, 108), (-27, 78)], STEEL_L),
                           poly([(0, 34), (27, 34), (27, 78), (0, 108)], STEEL)], "translate(64,-100) rotate(-28)"))
        body.append(group([rect(-13, -6, 26, 74, skin, 9), rect(-14, -8, 28, 40, shirt, 8)], "translate(36,-146) rotate(-34)"))
    elif not wave:
        body.append(rect(40, -154, 25, 78, skin, 9) + rect(39, -156, 27, 42, shirt, 8))
    body.append(rect(-65, -154, 25, 78, skin, 9) + rect(-66, -156, 27, 42, shirt, 8))
    mouth = ('<path d="M-13 -184 Q2 -170 17 -184" fill="none" stroke="#3A2A20" stroke-width="5" stroke-linecap="round"/>'
             if mood == "smile" else '<ellipse cx="2" cy="-181" rx="8" ry="9" fill="#3A2A20"/>')
    body += [rect(-32, -222, 64, 64, skin, 14), circle(-12, -197, 5.5, "#2A2320"), circle(16, -197, 5.5, "#2A2320"), mouth,
             '<path d="M-40 -214 Q-38 -264 0 -264 Q38 -264 40 -214 Z" fill="#FFC93C"/>',
             rect(-46, -219, 92, 12, "#E0A21B", 6), rect(-7, -266, 14, 48, "#FFE08A", 5), circle(0, -229, 11, CREAM)]
    return group(body, f"translate({x},{y}) scale({s * flip},{s})")


def lamp(x, y, s=1.0, reach=150):
    return "".join([glow(x, y + 14 * s, reach * s), rect(x - 16 * s, y - 12 * s, 32 * s, 12 * s, SLATE, 4),
                    rect(x - 11 * s, y, 22 * s, 20 * s, "#FFF1C2", 7)])


def bed(x, y, s=1.0):
    return group([rect(0, -120, 10, 120, SLATE), rect(150, -120, 10, 120, SLATE)]
                 + [rect(6, t, 148, 14, SLATE) + rect(10, t - 18, 140, 20, TEAL, 7) + rect(14, t - 26, 36, 18, CREAM, 7)
                    for t in (-34, -98)], f"translate({x},{y}) scale({s})")


def generator(x, y, s=1.0):
    return group([rect(0, -16, 150, 16, SLATE_D, 4), rect(14, -86, 90, 72, TEAL, 10), rect(14, -62, 90, 14, ORANGE),
                  circle(118, -52, 34, SLATE), circle(118, -52, 24, STEEL_L), rect(114, -82, 8, 60, SLATE), rect(88, -56, 60, 8, SLATE),
                  circle(34, -36, 7, "#8CFF7A")], f"translate({x},{y}) scale({s})")


def farm(x, y, s=1.0):
    out = [rect(0, -30, 170, 30, DIRT_D, 5), rect(0, -36, 170, 10, ORANGE_D, 4)]
    for i, h in enumerate((44, 62, 38, 56)):
        cx = 24 + i * 41
        out += [rect(cx - 6, -36 - h + 14, 12, h - 12, CREAM, 4),
                f'<path d="M{cx-23} {-36-h+18} Q{cx} {-36-h-26} {cx+23} {-36-h+18} Z" fill="{["#E8574A", "#F0A23C"][i % 2]}"/>']
    return group(out, f"translate({x},{y}) scale({s})")


def shelf(x, y, s=1.0):
    out = [rect(0, -130, 10, 130, "#6E4526"), rect(130, -130, 10, 130, "#6E4526")]
    for level, top in enumerate((-128, -86, -44)):
        out.append(rect(0, top + 32, 140, 9, "#A8713F"))
        for i in range(3):
            out.append(rect(18 + i * 38, top + 6, 27, 27, [ORANGE, TEAL, "#D9534A", LAMP][(i + level) % 4], 5))
    return group(out, f"translate({x},{y}) scale({s})")


def room(x, y, w, h, wall="#4B5A68", floor="#39434E"):
    out = [rect(x - 12, y - 12, w + 24, h + 24, SLATE_D, 10), rect(x, y, w, h, wall)]
    for i in range(1, int(w // 90) + 1):
        out.append(rect(x + i * 90, y, 4, h, "#3E4B57"))
    return out + [rect(x, y, w, 14, ORANGE), rect(x, y + h - 20, w, 20, floor)]


def crystal(x, y, s=1.0):
    out = [glow(x, y - 30 * s, 130 * s, "crystal")]
    for dx, h, w, t in ((-30, 58, 24, -16), (0, 96, 32, 3), (32, 66, 26, 20)):
        out.append(group([poly([(-w/2, 0), (-w/2, -h*.7), (0, -h), (w/2, -h*.7), (w/2, 0)], CRYSTAL),
                          poly([(0, 0), (0, -h), (w/2, -h*.7), (w/2, 0)], "#2FB9B0")], f"translate({x + dx*s},{y}) rotate({t}) scale({s})"))
    return "".join(out)


def rain(w, h, n, rng):
    return ['<g stroke="#C9D8FF" stroke-width="4" stroke-linecap="round" opacity=".5">' + "".join(
        f'<line x1="{x:.0f}" y1="{y:.0f}" x2="{x-14:.0f}" y2="{y+46:.0f}"/>'
        for x, y in ((rng.uniform(0, w), rng.uniform(0, h)) for _ in range(n))) + "</g>"]


def title(x, y, size, lines, anchor="start"):
    out = []
    for i, line in enumerate(lines):
        style = (f'x="{x}" y="{y + i * size * .98:.0f}" font-family="Arial Black, Arial" font-weight="900" font-size="{size}" '
                 f'text-anchor="{anchor}" stroke-linejoin="round"')
        out.append(f'<text {style} fill="{SLATE_D}" stroke="{SLATE_D}" stroke-width="{size*.22:.0f}">{line}</text>')
        out.append(f'<text {style} fill="{CREAM if i % 2 == 0 else ORANGE}">{line}</text>')
    return out


def icon_hatch():
    rng = random.Random(1)
    b = [rect(0, 0, 512, 512, "url(#storm)"), cloud(110, 70, 1.05, "#4A4583"), cloud(405, 60, 1.1, "#4A4583"), bolt(424, 128, .62)]
    b += [rect(0, 176, 512, 40, GRASS), rect(0, 206, 512, 14, GRASS_D)] + blocks(-10, 218, 9, 5, 60, DIRT, DIRT_D, rng)
    return document(512, 512, b + [glow(256, 280, 300)] + hatch(256, 288, 172))


def icon_cutaway():
    rng = random.Random(2)
    b = [rect(0, 0, 512, 512, "url(#storm)"), cloud(120, 64, 1.0, "#4A4583"), cloud(400, 56, 1.0, "#4A4583"), bolt(112, 122, .6)]
    b += [rect(0, 172, 512, 34, GRASS), rect(0, 198, 512, 12, GRASS_D)] + blocks(-10, 208, 9, 6, 60, DIRT, DIRT_D, rng)
    b += room(66, 236, 380, 238) + [lamp(256, 252, 1.7, 160), shelf(84, 454, .95), generator(312, 454, .86)]
    return document(512, 512, b + [person(256, 458, .82, wave=True)])


def icon_digger():
    rng = random.Random(3)
    b = [rect(0, 0, 512, 512, "url(#dark)")]
    b += blocks(0, 0, 8, 8, 64, STONE, STONE_D, rng, lambda c, r: 1 <= c <= 6 and 1 <= r <= 6 and not (c == 6 and r < 3))
    b += [rect(64, 432, 384, 16, STONE_D), glow(160, 200, 260), crystal(378, 440, 1.4)]
    return document(512, 512, b + [person(180, 440, 1.32, shovel=True)])


def thumb_storm():
    rng = random.Random(4)
    b = [rect(0, 0, 1920, 1080, "url(#storm)")]
    b += [cloud(x, y, s, "#454080") for x, y, s in ((250, 100, 1.9), (760, 70, 2.0), (1300, 90, 2.1), (1780, 90, 1.8))]
    b += rain(1920, 400, 90, rng) + [glow(1480, 250, 330, "flash"), bolt(1480, 256, 1.15)]
    b += [rect(0, 400, 1920, 52, GRASS), rect(0, 442, 1920, 18, GRASS_D)] + blocks(-20, 458, 22, 8, 90, DIRT, DIRT_D, rng)
    b += [rect(1180, 330, 190, 80, SLATE, 10), rect(1200, 350, 150, 60, SLATE_D), rect(1225, 400, 100, 130, "#4B5A68")]
    b += room(150, 530, 700, 230) + room(910, 530, 860, 230) + room(420, 820, 1060, 210)
    b += [rect(846, 640, 68, 100, "#4B5A68"), rect(846, 740, 68, 20, "#39434E"), rect(1180, 756, 100, 70, "#4B5A68")]
    b += [rect(1218, 750, 9, 282, ORANGE_D), rect(1262, 750, 9, 282, ORANGE_D)] + [rect(1218, 768 + i * 28, 50, 8, ORANGE) for i in range(9)]
    b += [lamp(x, 548, 1.6) for x in (330, 680, 1130, 1560)] + [lamp(x, 838, 1.6) for x in (640, 960, 1390)]
    b += [bed(185, 740, 1.15), shelf(660, 740, 1.05), generator(1530, 740, 1.3), farm(460, 1010, 1.2), farm(700, 1010, 1.2), crystal(1420, 1012, 1.0)]
    b += [person(500, 742, .72, TEAL, wave=True), person(1010, 742, .72, ORANGE), person(1390, 742, .72, "#E8574A", -1, wave=True),
          person(1085, 1012, .7, "#8E6BD9", shovel=True)]
    return document(1920, 1080, b + title(70, 190, 150, ["STORM ABOVE", "SAFE BELOW"]))


def thumb_depth():
    rng = random.Random(5)
    b = [rect(0, 0, 1920, 1080, "url(#day)"), cloud(1500, 60, .9, "#FFFFFF"), rect(0, 110, 1920, 40, GRASS), rect(0, 142, 1920, 12, GRASS_D)]

    def open_(c, r):
        return (8 <= c <= 11 and r < 9) or (r == 3 and 8 <= c <= 14) or (r == 6 and 8 <= c <= 15)
    for top, rows, light, dark, start in ((152, 3, DIRT, DIRT_D, 0), (452, 3, CLAY, CLAY_D, 3), (752, 4, STONE, STONE_D, 6)):
        b.append(rect(0, top, 1920, rows * 100, SLATE_D))
        b += blocks(0, top, 20, rows, 100, light, dark, rng, lambda c, r, s=start: open_(c, r + s))
    for x, y, color in ((300, 960, "#E08A4A"), (1330, 240, "#E08A4A"), (250, 690, "#C9A08C"), (1650, 600, "#C9A08C"), (700, 900, "#E08A4A")):
        b += [ngon(x + dx, y + dy, 20, 6, color, .3) for dx, dy in ((-20, 8), (16, -12), (22, 22))]
    b += [rect(870, 150, 12, 902, ORANGE_D), rect(930, 150, 12, 902, ORANGE_D)] + [rect(870, 170 + i * 38, 70, 9, ORANGE) for i in range(23)]
    b += [lamp(1165, 230, 1.8, 170), lamp(1240, 458, 1.6), lamp(1165, 690, 1.7, 170)]
    b += [generator(1230, 550, .75), crystal(1490, 850, 1.1), crystal(1130, 1050, 1.5)]
    b += [person(1430, 550, .37, TEAL, wave=True), person(1370, 850, .37, "#E8574A", shovel=True), person(1020, 1050, .72, shovel=True)]
    return document(1920, 1080, b + title(60, 300, 122, ["HOW DEEP", "CAN YOU", "GO?"]))


def thumb_flood():
    rng = random.Random(6)
    b = [rect(0, 0, 1920, 1080, "url(#dark)")] + blocks(0, 0, 20, 11, 100, STONE, STONE_D, rng)
    b += [rect(0, 210, 860, 690, "#26405C"), rect(0, 360, 860, 540, "url(#water)")]
    b.append('<path d="M0 372 Q110 322 215 368 T430 366 T645 370 T860 352 L860 400 L0 400 Z" fill="#BDEBFF"/>')
    b += [circle(rng.uniform(30, 830), rng.uniform(430, 870), rng.uniform(5, 16), "#BDEBFF", 'opacity=".5"') for _ in range(28)]
    b += [group([rect(-45, -45, 90, 90, "#A8713F", 6), rect(-45, -9, 90, 18, "#6E4526")], "translate(330,372) rotate(-14)"),
          group([rect(-50, -9, 100, 18, "#A8713F", 6), rect(-40, 0, 12, 50, "#6E4526"), rect(28, 0, 12, 50, "#6E4526")], "translate(600,560) rotate(28)")]
    b += room(1000, 210, 920, 690) + [rect(850, 170, 160, 760, SLATE_D, 10), rect(868, 190, 124, 720, SLATE, 8)]
    b += [rect(886, 230, 88, 640, TEAL, 8), rect(886, 330, 88, 40, TEAL_D), rect(886, 730, 88, 40, TEAL_D)] + wheel(930, 550, 74)
    b += [f'<path d="M{x} {y} q34 -46 78 -34" fill="none" stroke="#BDEBFF" stroke-width="10" stroke-linecap="round"/>' for x, y in ((1012, 850), (1012, 770))]
    b += [lamp(1290, 236, 2.4, 230), lamp(1700, 236, 2.4, 230), shelf(1720, 880, 1.25), generator(1460, 880, 1.35)]
    b += [person(1170, 882, 1.25, ORANGE, -1, mood="oh"), person(1370, 882, 1.15, TEAL, -1, wave=True)]
    return document(1920, 1080, b + title(960, 150, 140, ["HOLD THE DOOR!"], "middle"))


OUT.mkdir(parents=True, exist_ok=True)
for draw in (icon_hatch, icon_cutaway, icon_digger, thumb_storm, thumb_depth, thumb_flood):
    (OUT / (draw.__name__.replace("_", "-") + ".svg")).write_text(draw(), encoding="utf-8")
print("Wrote 6 concepts to", OUT)
