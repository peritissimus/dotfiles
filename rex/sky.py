"""A sunset drawn in terminal cells. Each upper half block paints two pixels."""

from itertools import groupby
from random import Random
from shutil import get_terminal_size

GOLD = (255, 212, 148)


def mix(a, b, t):
    return tuple(round(x + (y - x) * t) for x, y in zip(a, b))


def sky_colors(w, horizon, sun, radius, rng):
    altitude = horizon // 2
    sky = [(12, 16, 41), (47, 36, 103), (145, 85, 178), (255, 126, 150), GOLD]
    pixels = []
    for y in range(horizon):
        t = 4 * y / horizon
        i = int(t)
        tone = mix(sky[i], sky[i + 1], t - i)
        row = [tone] * w
        if y < altitude and rng.random() < 0.8:
            row[rng.randrange(w)] = (179, 184, 242)
        for x in range(w):
            distance = (x - sun) ** 2 + (y - altitude) ** 2
            if distance <= (radius + 0.35) ** 2:
                row[x] = mix((255, 252, 210), GOLD, y / horizon)
            elif distance < (2 * radius) ** 2:
                row[x] = mix(tone, GOLD, 0.18 * (1 - distance / (4 * radius**2)))
        pixels.append(row)

    return pixels


def mountains(pixels, w, h, rng):
    horizon = len(pixels)
    # Ridges are sampled from left to right as fractions of the total height.
    ridges = [
        ((117, 73, 157), [0.5, 0.43, 0.34, 0.46, 0.42, 0.51, 0.55, 0.5, 0.42, 0.35, 0.47]),
        ((63, 50, 123), [0.42, 0.50, 0.55, 0.46, 0.54, 0.61, 0.60, 0.57, 0.51, 0.53, 0.46]),
        ((28, 30, 77), [0.48, 0.56, 0.58, 0.63, 0.67, 0.70, 0.70, 0.67, 0.64, 0.57, 0.53]),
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
        water = mix((131, 88, 162), (22, 27, 67), y / (h - horizon))
        offset = rng.randint(-1, 1)
        row = [mix(pixels[horizon - 1 - y][(x + offset) % w], water, 0.6) for x in range(w)]
        for _ in range(w // 8):
            x = rng.randrange(w - 3)
            row[x : x + 3] = [water] * 3
        if rng.random() < 0.83:
            size = rng.randint(1, radius + 1)
            x = sun - size // 2 + rng.randint(-radius // 2, radius // 2)
            row[x : x + size] = [mix(GOLD, water, y / h)] * size
        pixels.append(row)


def shore(pixels, w, h, rng, right):
    # A solid shoreline with stepped tiers of pine branches.
    ink = (11, 14, 32)

    def paint(x, y):
        pixels[y][w - 1 - x if right else x] = ink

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
    if width < 24 or height < 6:
        return
    image = landscape(width, height * 2)
    print()
    for upper, lower in zip(image[::2], image[1::2]):
        line = [" "]
        for (fg, bg), run in groupby(zip(upper, lower)):
            line.append("\033[38;2;%d;%d;%d;48;2;%d;%d;%dm" % (fg + bg))
            line.append("▀" * len(list(run)))
        print("".join(line) + "\033[0m")
    print()


if __name__ == "__main__":
    draw()
