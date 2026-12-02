#!/usr/bin/env python3
"""Rebuild the raster app icons the export presets use, from the approved for-dark-bg wolf mark.

Usage: python3 scripts/make_app_icons.py
Needs rsvg-convert (librsvg 2.58 or later, for --page-width) and ImageMagick 7 (magick) on PATH.
No environment variables. The source, apps/docs/public/wolf-override-mark.svg (asset register entry
wolf-override-logo-mark), is only rendered, never redrawn. Writes into apps/game/assets/brand/,
replacing earlier copies; rebuilding with the same tools gives byte-identical files:

  mobile-icon.png              1024 px opaque square: the whole 512-unit mark canvas on navy
                               (iOS fallback icon and the Android icon before Android 8.0)
  android-icon-foreground.png  432 px transparent adaptive-icon foreground, the mark inside the 66 dp safe zone
  android-icon-background.png  432 px navy adaptive-icon background (Godot also shows it behind the Android 12+ splash)
  wolf-override.ico            Windows icon with the six sizes Godot 4.7.2 embeds: 16, 32, 48, 64, 128 and 256 px

The Apple icons come from the Icon Composer package instead: see apps/game/apple-icons/README.md.
"""

import shutil
import struct
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MARK = ROOT / "apps" / "docs" / "public" / "wolf-override-mark.svg"
OUT = ROOT / "apps" / "game" / "assets" / "brand"

# The mark's own silhouette navy (#091533 in the SVG): the dark ground its for-dark-bg colours are made for.
NAVY = "#091533"

# Adaptive icon geometry, from developer.android.com/develop/ui/views/launch/icon_design_adaptive:
# each layer is 108 dp, which is 432 px at the 4 px/dp xxxhdpi density Godot asks for. Launchers show
# only the central 72 dp through a circle, squircle or rounded square, and never clip the central
# 66 dp circle, whose radius is 33 dp = 132 px.
LAYER_PX = 432
SAFE_RADIUS_PX = 132
# The mark's smallest enclosing circle, measured from a 2048 px render of the SVG: centre (256, 248.6),
# radius 224.3 in its 512-unit viewBox. Drawing the 512 units at 292 px makes that radius 128 px, leaving
# 4 px (1 dp) of anti-aliasing margin inside the safe zone. The offsets move the circle's centre to the
# layer centre (216, 216): 216 - 256 * 292 / 512 = 70 and 216 - 248.6 * 292 / 512 = 74.
MARK_PX, MARK_LEFT_PX, MARK_TOP_PX = 292, 70, 74

# Godot 4.7.2 copies exactly these square sizes from an .ico into the .exe (TemplateModifier, icon_size[]).
WINDOWS_SIZES = (16, 32, 48, 64, 128, 256)


def fail(message: str) -> None:
    """Print message to stderr with the script's name and exit with status 1."""
    print(f"make_app_icons: {message}", file=sys.stderr)
    sys.exit(1)


def render(destination: Path, *options: str) -> None:
    """Rasterize the mark with rsvg-convert, which writes PNGs without timestamps."""
    subprocess.run(["rsvg-convert", *options, str(MARK), "-o", str(destination)], check=True)


def check_safe_zone(foreground: Path) -> None:
    """Fail if any visible pixel of the foreground lies outside the 66 dp safe-zone circle."""
    centre = LAYER_PX // 2
    outside = subprocess.run(
        ["magick", str(foreground), "-alpha", "extract",
         "(", "-size", f"{LAYER_PX}x{LAYER_PX}", "xc:white", "-fill", "black",
         "-draw", f"circle {centre},{centre} {centre},{centre - SAFE_RADIUS_PX}", ")",
         "-compose", "multiply", "-composite", "-format", "%[fx:maxima]", "info:"],
        check=True, capture_output=True, text=True).stdout.strip()
    if outside != "0":
        fail("the Android foreground reaches outside the 66 dp safe zone; check MARK_PX and the offsets")


def write_ico(destination: Path, pngs: list[Path]) -> None:
    """Write a Windows .ico whose entries are PNG images (supported since Windows Vista).

    ImageMagick stores every size as an uncompressed bitmap (about 370 KB for these six); PNG entries keep
    the file near 31 KB, the same encoding Godot uses when it builds the .exe icon from a PNG itself.
    Each ICONDIRENTRY stores 0 for a 256 px width or height, as the format requires.
    """
    blobs = [png.read_bytes() for png in pngs]
    offset = 6 + 16 * len(blobs)
    entries = b""
    for blob in blobs:
        width, height = struct.unpack(">II", blob[16:24])
        entries += struct.pack("<BBBBHHII", width % 256, height % 256, 0, 0, 1, 32, len(blob), offset)
        offset += len(blob)
    destination.write_bytes(struct.pack("<HHH", 0, 1, len(blobs)) + entries + b"".join(blobs))


def main() -> None:
    """Check rsvg-convert and magick, then write the four icon files, checking that the Android
    foreground stays inside its safe zone."""
    for tool in ("rsvg-convert", "magick"):
        if shutil.which(tool) is None:
            fail(f"install {tool} (librsvg and ImageMagick 7) to rebuild the app icons")

    # Full-bleed square: iOS rounds the corners itself, and Android before 8.0 shows the file as it is.
    render(OUT / "mobile-icon.png", "-w", "1024", "-h", "1024", "-b", NAVY)

    foreground = OUT / "android-icon-foreground.png"
    render(foreground, "--page-width", str(LAYER_PX), "--page-height", str(LAYER_PX),
           "--left", str(MARK_LEFT_PX), "--top", str(MARK_TOP_PX), "-w", str(MARK_PX), "-h", str(MARK_PX))
    check_safe_zone(foreground)
    # PNG24 keeps the background opaque RGB; leaving out ImageMagick's date chunks keeps rebuilds identical.
    subprocess.run(["magick", "-size", f"{LAYER_PX}x{LAYER_PX}", f"xc:{NAVY}", "-define",
                    "png:exclude-chunks=date,time", f"PNG24:{OUT / 'android-icon-background.png'}"], check=True)

    # Render each Windows size from the vector rather than shrinking one bitmap, so small sizes stay sharp.
    with tempfile.TemporaryDirectory() as scratch:
        pngs = []
        for size in WINDOWS_SIZES:
            png = Path(scratch) / f"{size}.png"
            render(png, "-w", str(size), "-h", str(size), "-b", NAVY)
            pngs.append(png)
        write_ico(OUT / "wolf-override.ico", pngs)
    print(f"Rebuilt the mobile, Android adaptive and Windows icons in {OUT.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
