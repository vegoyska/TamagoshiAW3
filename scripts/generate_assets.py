#!/usr/bin/env python3
"""
Pure-Python RGB PNG AppIcon & Assets.xcassets generator for TamagoshiAW3.
Generates 24-bit RGB (color_type=2, NO alpha channel) retro pixel-art icons
for both iOS (iPhone 16 Pro) and watchOS 8 (Apple Watch Series 3 38mm/42mm).
"""

import json
import struct
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

# 16x16 retro Tamagoshi mascot icon design
ICON_GRID = [
    "................",
    "..BBBBBBBBBBBB..",
    ".BDDDDDDDDDDDDB.",
    ".BDGGGGGGGGGDB..",
    ".BDG........GDB.",
    ".BDG..KKKK..GDB.",
    ".BDG.KGGGGK.GDB.",
    ".BDGKGEGGEGK.DB.",
    ".BDGKGGGGGGKGDB.",
    ".BDGKGRGGRGKGDB.",
    ".BDG.KGGGGK.GDB.",
    ".BDG..K..K..GDB.",
    ".BDGGGGGGGGGGDB.",
    ".BDDDDDDDDDDDDB.",
    "..BBYBBYBBYBBB..",
    "................",
]

PALETTE = {
    ".": (14, 18, 28),      # Deep OLED dark slate
    "B": (42, 54, 78),      # Retro casing bezel
    "D": (18, 30, 26),      # CRT screen dark green
    "G": (62, 238, 152),    # Neon Tamagoshi mint green
    "K": (10, 24, 18),      # Pixel outline
    "E": (255, 255, 255),   # Bright eye glint
    "R": (255, 102, 148),   # Pixel blush
    "Y": (255, 208, 64),    # Retro arcade button yellow
}


def make_png_rgb(width: int, height: int, rgb_bytes: bytes) -> bytes:
    """Encode raw tightly-packed RGB bytes into a valid 24-bit RGB PNG (no alpha)."""
    assert len(rgb_bytes) == width * height * 3

    def chunk(tag: bytes, data: bytes) -> bytes:
        crc = zlib.crc32(tag + data) & 0xFFFFFFFF
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", crc)

    raw_rows = bytearray()
    stride = width * 3
    for y in range(height):
        raw_rows.append(0)  # Filter type 0 (None)
        raw_rows.extend(rgb_bytes[y * stride : (y + 1) * stride])

    ihdr = struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)  # 8-bit RGB (color_type=2)
    return (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", ihdr)
        + chunk(b"IDAT", zlib.compress(bytes(raw_rows), level=9))
        + chunk(b"IEND", b"")
    )


def render_icon(size: int) -> bytes:
    """Render 16x16 pixel art scaled with crisp nearest-neighbor interpolation."""
    buf = bytearray(size * size * 3)
    grid_h = len(ICON_GRID)
    grid_w = len(ICON_GRID[0])
    for y in range(size):
        gy = (y * grid_h) // size
        row = ICON_GRID[gy]
        for x in range(size):
            gx = (x * grid_w) // size
            r, g, b = PALETTE.get(row[gx], PALETTE["."])
            idx = (y * size + x) * 3
            buf[idx] = r
            buf[idx + 1] = g
            buf[idx + 2] = b
    return make_png_rgb(size, size, bytes(buf))


def write_json(path: Path, obj: dict) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(obj, indent=2) + "\n", encoding="utf-8")


def generate_accent_color(catalog_dir: Path) -> None:
    write_json(
        catalog_dir / "AccentColor.colorset" / "Contents.json",
        {
            "colors": [
                {
                    "color": {
                        "color-space": "srgb",
                        "components": {
                            "alpha": "1.000",
                            "blue": "0.596",
                            "green": "0.933",
                            "red": "0.243",
                        },
                    },
                    "idiom": "universal",
                }
            ],
            "info": {"author": "xcode", "version": 1},
        },
    )


def generate_ios_assets() -> int:
    catalog = ROOT / "Resources" / "iOS" / "Assets.xcassets"
    iconset = catalog / "AppIcon.appiconset"
    iconset.mkdir(parents=True, exist_ok=True)
    write_json(catalog / "Contents.json", {"info": {"author": "xcode", "version": 1}})
    generate_accent_color(catalog)

    specs = [
        {"idiom": "iphone", "scale": "2x", "size": "60x60", "px": 120, "filename": "icon-60@2x.png"},
        {"idiom": "iphone", "scale": "3x", "size": "60x60", "px": 180, "filename": "icon-60@3x.png"},
        {"idiom": "ios-marketing", "scale": "1x", "size": "1024x1024", "px": 1024, "filename": "icon-1024.png"},
    ]
    images = []
    for s in specs:
        (iconset / s["filename"]).write_bytes(render_icon(s["px"]))
        images.append(
            {
                "filename": s["filename"],
                "idiom": s["idiom"],
                "scale": s["scale"],
                "size": s["size"],
            }
        )
    write_json(iconset / "Contents.json", {"images": images, "info": {"author": "xcode", "version": 1}})
    return len(specs)


def generate_watchos_assets() -> int:
    catalog = ROOT / "Resources" / "watchOS" / "Assets.xcassets"
    iconset = catalog / "AppIcon.appiconset"
    iconset.mkdir(parents=True, exist_ok=True)
    write_json(catalog / "Contents.json", {"info": {"author": "xcode", "version": 1}})
    generate_accent_color(catalog)

    specs = [
        {"idiom": "watch", "role": "notificationCenter", "subtype": "38mm", "scale": "2x", "size": "24x24", "px": 48, "filename": "watch-24@2x.png"},
        {"idiom": "watch", "role": "notificationCenter", "subtype": "42mm", "scale": "2x", "size": "27.5x27.5", "px": 55, "filename": "watch-27.5@2x.png"},
        {"idiom": "watch", "role": "companionSettings", "scale": "2x", "size": "29x29", "px": 58, "filename": "watch-29@2x.png"},
        {"idiom": "watch", "role": "companionSettings", "scale": "3x", "size": "29x29", "px": 87, "filename": "watch-29@3x.png"},
        {"idiom": "watch", "role": "appLauncher", "subtype": "38mm", "scale": "2x", "size": "40x40", "px": 80, "filename": "watch-40@2x.png"},
        {"idiom": "watch", "role": "appLauncher", "subtype": "40mm", "scale": "2x", "size": "44x44", "px": 88, "filename": "watch-44@2x.png"},
        {"idiom": "watch", "role": "appLauncher", "subtype": "44mm", "scale": "2x", "size": "50x50", "px": 100, "filename": "watch-50@2x.png"},
        {"idiom": "watch", "role": "quickLook", "subtype": "38mm", "scale": "2x", "size": "86x86", "px": 172, "filename": "watch-86@2x.png"},
        {"idiom": "watch", "role": "quickLook", "subtype": "42mm", "scale": "2x", "size": "98x98", "px": 196, "filename": "watch-98@2x.png"},
        {"idiom": "watch", "role": "quickLook", "subtype": "44mm", "scale": "2x", "size": "108x108", "px": 216, "filename": "watch-108@2x.png"},
        {"idiom": "watch-marketing", "scale": "1x", "size": "1024x1024", "px": 1024, "filename": "watch-1024.png"},
    ]
    images = []
    for s in specs:
        (iconset / s["filename"]).write_bytes(render_icon(s["px"]))
        entry = {
            "filename": s["filename"],
            "idiom": s["idiom"],
            "scale": s["scale"],
            "size": s["size"],
        }
        if "role" in s:
            entry["role"] = s["role"]
        if "subtype" in s:
            entry["subtype"] = s["subtype"]
        images.append(entry)
    write_json(iconset / "Contents.json", {"images": images, "info": {"author": "xcode", "version": 1}})
    return len(specs)


def main() -> None:
    ios_count = generate_ios_assets()
    watch_count = generate_watchos_assets()
    print(f"Generated {ios_count} iOS RGB icons and {watch_count} watchOS RGB icons successfully.")


if __name__ == "__main__":
    main()
