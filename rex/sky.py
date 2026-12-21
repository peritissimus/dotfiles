"""A sunset drawn in terminal cells. Each upper half block paints two pixels."""

from itertools import groupby
from os import getenv
from random import Random
from shutil import get_terminal_size

# ANSI foreground codes. The corresponding background code is ten higher.
BLACK, ROSE, GOLD, BLUE, VIOLET = 30, 31, 33, 34, 35
SHADOW, PEACH, LIGHT, LILAC, STAR = 90, 91, 93, 95, 97


def sky_colors(w, horizon, sun, radius, rng):
    altitude = horizon // 2
    sky = [BLACK, SHADOW, SHADOW, BLUE, VIOLET, LILAC, ROSE, PEACH, PEACH]
    pixels = []
    for y in range(horizon):
        row = [sky[y * len(sky) // horizon]] * w
        if y < altitude and rng.random() < 0.8:
            row[rng.randrange(w)] = STAR
        for x in range(w):
            distance = (x - sun) ** 2 + (y - altitude) ** 2
            if distance <= (radius + 0.35) ** 2:
                row[x] = LIGHT if y <= altitude else GOLD
        pixels.append(row)
    return pixels


def mountains(pixels, w, h, rng):
    horizon = len(pixels)
    # Ridges are sampled from left to right as fractions of the total height.
    ridges = [
        (VIOLET, [0.5, 0.43, 0.34, 0.46, 0.42, 0.51, 0.55, 0.5, 0.42, 0.35, 0.47]),
        (BLUE, [0.42, 0.50, 0.55, 0.46, 0.54, 0.61, 0.60, 0.57, 0.51, 0.53, 0.46]),
        (SHADOW, [0.48, 0.56, 0.58, 0.63, 0.67, 0.70, 0.70, 0.67, 0.64, 0.57, 0.53]),
    ]
    for shade, heights in ridges:
        for x in range(w):
            t = x / w * (len(heights) - 1)
            i = int(t)
            top = h * (heights[i] + (heights[i + 1] - heights[i]) * (t - i))
            for y in range(int(top + rng.random()), horizon):
                pixels[y][x] = shade


def reflection(pixels, w, h, sun, radius, rng):
    horizon = len(pixels)
    for y in range(h - horizon):
        offset = rng.randint(-1, 1)
        row = [SHADOW] * w
        for _ in range(w // 8):
            x = rng.randrange(w - 4)
            reflected = pixels[horizon - 1 - y][(x + offset) % w]
            ripple = BLUE if reflected == SHADOW else VIOLET
            row[x : x + 3] = [ripple] * 3
        if rng.random() < 0.85:
            size = rng.randint(1, radius)
            x = sun - size // 2 + rng.randint(-radius // 2, radius // 2)
            row[x : x + size] = [GOLD if y % 3 else LIGHT] * size
        pixels.append(row)


def shore(pixels, w, h, rng, right):
    # A solid shoreline with stepped tiers of pine branches.
    def paint(x, y):
        pixels[y][w - 1 - x if right else x] = BLACK

    for x in range(w // 3):
        base = int(h * (0.68 + 0.94 * x / w))
        for y in range(base, h):
            paint(x, y)
    for pos, height in [(0.015, 0.28), (0.08, 0.47), (0.16, 0.25), (0.22, 0.31), (0.275, 0.14)]:
        center = int(w * pos)
        base = int(h * (0.68 + 0.94 * pos))
        tip = base - round(h * height * rng.uniform(0.78, 1.06))
        for y in range(tip, base + 1):
            d = y - tip
            spread = max(0, (d + 1) // 4 - (d % 4 in (1, 2)))
            for x in range(max(0, center - spread), center + spread + 1):
                paint(x, y)


def landscape(w, h):
    rng = Random(42)
    sun, radius = int(w * 0.63), round(h * 0.13)
    pixels = sky_colors(w, int(h * 0.70), sun, radius, rng)
    mountains(pixels, w, h, rng)
    reflection(pixels, w, h, sun, radius, rng)
    for right in (False, True):
        shore(pixels, w, h, rng, right)
    return pixels


def draw():
    columns, rows = get_terminal_size()
    width, height = min(columns - 4, 120), min(rows - 17, columns // 3, 36)
    if width < 24 or height < 6 or getenv("NO_COLOR") or getenv("TERM") == "dumb":
        return
    image = landscape(width, height * 2)
    print()
    for upper, lower in zip(image[::2], image[1::2]):
        line = [" "]
        for (fg, bg), run in groupby(zip(upper, lower)):
            line.append(f"\033[{fg};{bg + 10}m")
            line.append("▀" * len(list(run)))
        print("".join(line) + "\033[0m")
    print()


if __name__ == "__main__":
    draw()
