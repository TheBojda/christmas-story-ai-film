#!/usr/bin/env python3

import argparse
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageOps

parser = argparse.ArgumentParser()
parser.add_argument("background")
parser.add_argument("text")
parser.add_argument("output")
parser.add_argument("--font-size", type=int, default=44)
parser.add_argument("--darken", type=float, default=0.4)
parser.add_argument("--margin", type=int, default=180)
parser.add_argument("--font", default=(
    "/usr/share/fonts/truetype/dejavu/DejaVuSerif.ttf"
))
args = parser.parse_args()

WIDTH = 1920
HEIGHT = 1080

image = Image.open(args.background).convert("RGB")
image = ImageOps.fit(image, (WIDTH, HEIGHT))

# Darken background
image = Image.blend(
    image,
    Image.new("RGB", image.size, "black"),
    args.darken
)

draw = ImageDraw.Draw(image)
text = Path(args.text).read_text(encoding="utf-8").strip()
max_width = WIDTH - 2 * args.margin


def wrap_text(text, font):
    lines = []

    for paragraph in text.split("\n"):
        if not paragraph.strip():
            lines.append("")
            continue

        line = ""

        for word in paragraph.split():
            candidate = f"{line} {word}".strip()

            if draw.textlength(candidate, font=font) > max_width:
                lines.append(line)
                line = word
            else:
                line = candidate

        lines.append(line)

    return lines


# Automatically reduce font size if necessary
font_size = args.font_size

while font_size > 12:
    font = ImageFont.truetype(args.font, font_size)
    lines = wrap_text(text, font)

    line_height = int(font_size * 1.5)
    total_height = len(lines) * line_height

    if total_height <= HEIGHT - 160:
        break

    font_size -= 1

# Vertically centered text
y = (HEIGHT - total_height) // 2

for line in lines:
    draw.text(
        (args.margin, y),
        line,
        font=font,
        fill="white",
        stroke_width=1,
        stroke_fill="black"
    )

    y += line_height

image.save(args.output)
print(f"Saved: {args.output}")