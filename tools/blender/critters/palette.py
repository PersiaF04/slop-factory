# Critter palette (#1611 art): 64 named colours shared by every critter. Each face of a game
# mesh is UV-mapped onto one cell of palette.png, so all critters share one texture upload.
import bpy

# Palette: 64 named colours (sRGB hex). Order is the cell order in palette.png, row-major from
# the top-left; never reorder or remove a colour once meshes are uploaded (their UVs point here).
PALETTE = [
    # row 1: whites, creams, greys, ink
    "ink:1B2240", "white:FFFFFF", "cloud:F4F8FF", "cream:FFF3D6", "fog:D9E2EE", "stone:9AA3B5", "slate:5B6478", "char:2E2A33",
    # row 2: blues
    "sky:4DABF7", "skylight:A5D8FF", "skydeep:1C7ED6", "navy:243B73", "ice:C5F6FA", "teal:20C3B0", "cloudshade:BFD6F6", "storm:6B7A99",
    # row 3: greens
    "mint:7FE0C2", "leaf:69DB7C", "fern:2F9E44", "moss:5C7F3A", "lime:C0EB75", "jade:12B886", "sage:A9C5A0", "pine:1F5F3F",
    # row 4: yellows, oranges
    "sun:FFD43B", "gold:FFC94D", "butter:FFE89A", "amber:FFA94D", "orange:FF8A3D", "rust:D9480F", "honey:F2A93B", "cheese:FFD25E",
    # row 5: reds, pinks
    "red:FA5252", "cherry:C92A2A", "pink:FF9DB3", "blush:FFB8C8", "rose:F06595", "coral:FF8787", "salmon:FFA8A8", "berry:A61E4D",
    # row 6: purples
    "lilac:D0BFFF", "violet:9775FA", "grape:7048E8", "plum:5F3DC4", "orchid:E599F7", "magenta:CC5DE8", "dusk:845EF7", "night:3B2F6B",
    # row 7: browns, food
    "toast:E8B26A", "crust:B5763A", "cocoa:7A4A2A", "bark:8B5A2B", "sand:EBD3A0", "pasta:F4D27A", "meatball:9C4A2E", "tomato:E03131",
    # row 8: specials
    "jelly:FF6FB5", "gummy:FFB347", "yarn:E64980", "thimble:CED4DA", "void:120E24", "starlight:FFF9DB", "neon:5CFFE1", "cosmic:B197FC",
]
NAMES = [p.split(":")[0] for p in PALETTE]
HEX = {p.split(":")[0]: p.split(":")[1] for p in PALETTE}
GRID = 8


def cell_uv(name):
    i = NAMES.index(name)
    col, row = i % GRID, i // GRID
    return ((col + 0.5) / GRID, 1 - (row + 0.5) / GRID)  # UV origin is bottom-left


def srgb_to_linear(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(((x + 0.055) / 1.055) ** 2.4 if x > 0.04045 else x / 12.92 for x in c)


def write_palette_png(path, cell=32):
    """The shared palette texture: GRID x GRID solid cells, `cell` pixels each."""
    size = GRID * cell
    img = bpy.data.images.new("palette", size, size, alpha=False)
    px = [0.0] * (size * size * 4)
    for i, name in enumerate(NAMES):
        r, g, b = srgb_to_linear(HEX[name])
        col, row = i % GRID, i // GRID
        for y in range(cell):
            yy = size - 1 - (row * cell + y)
            for x in range(cell):
                o = (yy * size + col * cell + x) * 4
                px[o:o + 4] = (r, g, b, 1.0)
    img.pixels = px
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    return img


