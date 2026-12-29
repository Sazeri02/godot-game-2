"""Paints the menu surfaces: a printed show schedule and hand-painted boards.
Run from the repository root: python3 ui/theme/make_textures.py"""
import numpy as np
from PIL import Image, ImageDraw

SIZE = 256
rng = np.random.default_rng(1974)


def noise(cell_x, cell_y):
    """Smooth noise that tiles, one value per cell_x by cell_y pixels."""
    small = rng.random((SIZE // cell_y, SIZE // cell_x))
    wrapped = np.pad(small, 1, mode="wrap")
    big = Image.fromarray((wrapped * 255).astype(np.uint8)).resize(
        (wrapped.shape[1] * cell_x, wrapped.shape[0] * cell_y), Image.BICUBIC)
    return np.asarray(big, dtype=float)[cell_y:cell_y + SIZE, cell_x:cell_x + SIZE] / 255 - 0.5


def save(name, rgb):
    Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8)).save("ui/theme/%s.png" % name, optimize=True)


def edge(depth):
    """1 at the rim, falling to 0 `depth` pixels in, a little ragged."""
    y, x = np.mgrid[0:SIZE, 0:SIZE]
    near = np.minimum(np.minimum(x, SIZE - 1 - x), np.minimum(y, SIZE - 1 - y))
    return np.clip(1 - (near + noise(8, 8) * 5) / depth, 0, 1)


def paper():
    """Printer's off-white with a black keyline ruled round it."""
    base = np.array([243, 241, 233], dtype=float)
    out = base + (noise(2, 2) * 7 + noise(64, 64) * 4)[..., None]
    image = Image.fromarray(np.clip(out, 0, 255).astype(np.uint8))
    ImageDraw.Draw(image).rectangle([6, 6, SIZE - 7, SIZE - 7], outline=(28, 27, 25), width=2)
    image.save("ui/theme/paper.png", optimize=True)


def board(name, colour, wear):
    grain = noise(128, 2) * 16 + noise(32, 4) * 9 + noise(2, 2) * 6
    out = np.array(colour, dtype=float) + grain[..., None]
    # Paint rubbed through to the wood along the edges.
    rubbed = (edge(10) * (noise(16, 4) + noise(4, 4) + 0.55) > 0.5)[..., None]
    out = np.where(rubbed, out * (1 - wear) + np.array([122, 92, 58]) * wear, out)
    out -= edge(4)[..., None] * 48
    image = Image.fromarray(np.clip(out, 0, 255).astype(np.uint8))
    draw = ImageDraw.Draw(image)
    # A screw head in each corner.
    for x in (10, SIZE - 11):
        for y in (10, SIZE - 11):
            draw.ellipse([x - 3, y - 3, x + 3, y + 3], fill=(88, 82, 72))
            draw.line([x - 2, y + 2, x + 2, y - 2], fill=(40, 36, 30))
    image.save("ui/theme/%s.png" % name, optimize=True)


paper()
board("board_green", [30, 62, 47], 0.55)
board("board_white", [226, 220, 204], 0.5)
board("board_red", [150, 36, 30], 0.45)
board("board_yellow", [233, 184, 47], 0.45)
