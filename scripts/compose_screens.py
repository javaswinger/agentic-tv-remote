#!/usr/bin/env python3
"""Joins the screenshot test's images into one picture: the whole remote screen (two
screenshots joined where they overlap) beside the Find it results.

Usage: compose_screens.py <folder with the PNGs> <output.png>. Needs Pillow.
"""
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont, ImageStat


def scroll_offset(top, bottom):
    """How far the page scrolled between the two shots, found by matching a strip of pixels.

    The strip is tall (about a twelfth of the screen) so it always holds some buttons: a thin
    strip of plain background matches in several places.
    """
    h = top.height // 12
    y0 = top.height - top.height // 32 - h          # just above the home indicator
    strip = top.crop((0, y0, top.width, y0 + h))
    best = None
    for off in range(40, y0 - top.height // 5):     # keep the match below the pinned header
        y = y0 - off
        diff = ImageChops.difference(strip, bottom.crop((0, y, bottom.width, y + h)))
        score = sum(ImageStat.Stat(diff).sum)
        if best is None or score < best[0]:
            best = (score, off)
    return best[1]


def whole_page(top, bottom):
    off = scroll_offset(top, bottom)
    cut = top.height - top.height // 32             # just above the home indicator
    end = bottom.height - bottom.height // 32
    page = Image.new("RGB", (top.width, cut + end - (cut - off)), bottom.getpixel((20, end - 10)))
    page.paste(top.crop((0, 0, top.width, cut)), (0, 0))
    page.paste(bottom.crop((0, cut - off, bottom.width, end)), (0, cut))
    return page


def card(im, scale):
    im = im.resize((int(im.width * scale), int(im.height * scale)), Image.LANCZOS)
    mask = Image.new("L", im.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, im.width - 1, im.height - 1), radius=56, fill=255)
    return im, mask


def font(size):
    for path in ("/System/Library/Fonts/SFNS.ttf", "/System/Library/Fonts/Helvetica.ttc"):
        try:
            f = ImageFont.truetype(path, size)
            try:
                f.set_variation_by_name("Semibold")
            except Exception:
                pass
            return f
        except OSError:
            continue
    return ImageFont.load_default()


def main(folder, out):
    load = lambda name: Image.open(f"{folder}/{name}.png").convert("RGB")
    panels = [
        (whole_page(load("1-remote-top"), load("2-remote-bottom")), "The remote (whole screen, scrolled)"),
        (load("3-find"), "Find it: ratings and where to watch"),
    ]
    cards = [card(im, 0.5) + (title,) for im, title in panels]

    margin, gap, top = 80, 100, 150
    width = margin * 2 + sum(c[0].width for c in cards) + gap * (len(cards) - 1)
    height = top + max(c[0].height for c in cards) + margin
    canvas = Image.new("RGB", (width, height), (255, 255, 255))

    shadow = Image.new("L", (width, height), 0)
    draw_shadow = ImageDraw.Draw(shadow)
    x, spots = margin, []
    for im, _, _ in cards:
        spots.append(x)
        draw_shadow.rounded_rectangle((x, top + 14, x + im.width, top + im.height + 14), radius=56, fill=70)
        x += im.width + gap
    canvas.paste(Image.new("RGB", (width, height), (40, 70, 70)), (0, 0), shadow.filter(ImageFilter.GaussianBlur(24)))

    draw = ImageDraw.Draw(canvas)
    caption = font(40)
    for x, (im, mask, title) in zip(spots, cards):
        canvas.paste(im, (x, top), mask)
        w = draw.textlength(title, font=caption)
        draw.text((x + (im.width - w) / 2, top - 80), title, font=caption, fill=(14, 110, 104))
    canvas.save(out)
    print(f"Saved {out} ({width} × {height})")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2])
