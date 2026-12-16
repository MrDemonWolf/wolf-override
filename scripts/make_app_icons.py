#!/usr/bin/env python3
"""Export app and site icons from the mechanical wolf in the Apple Icon Composer package.

Usage: python3 scripts/make_app_icons.py
Needs rsvg-convert (librsvg) and ImageMagick 7 (magick) on PATH. No environment variables.
Run scripts/make_brand.py to rebuild these icons and the press kit artwork together.
"""

import shutil
import struct
import subprocess
import sys
from pathlib import Path
from xml.etree import ElementTree

ROOT = Path(__file__).resolve().parents[1]
PUBLIC = ROOT / "apps/website/public"
OUT = ROOT / "apps/game/assets/brand"
MASCOT = ROOT / "apps/game/apple-icons/WolfIcon.icon/Assets/Wolf-mascot.svg"
NAVY = "#091533"

# Adaptive icon geometry, from developer.android.com/develop/ui/views/launch/icon_design_adaptive:
# each layer is 108 dp, which is 432 px at the 4 px/dp xxxhdpi density Godot asks for. Launchers show
# only the central 72 dp through a circle, squircle or rounded square, and never clip the central
# 66 dp circle, whose radius is 33 dp = 132 px.
LAYER_PX = 432
SAFE_RADIUS_PX = 132
# The 1024 px master has a silhouette centered at (517, 497), with all pixels within 296 px.
# 0.43 × 296 = 127.28 px. This leaves over 4 px inside the safe zone for edge smoothing.
ADAPTIVE_SCALE = 0.43

# Godot 4.7.2 copies exactly these square sizes from an .ico into the .exe (TemplateModifier, icon_size[]).
WINDOWS_SIZES = (16, 32, 48, 64, 128, 256)
# Cover browser tabs, Orca's 64 px website lookup and the site's standalone 96 px PNG.
FAVICON_SIZES = (16, 32, 48, 64, 96)


def fail(message: str) -> None:
    """Print message to stderr with the script's name and exit with status 1."""
    print(f"make_app_icons: {message}", file=sys.stderr)
    sys.exit(1)


def svg(width: int, height: int, contents: str, label: str) -> str:
    """Wrap trusted artwork in its own SVG with intrinsic pixel dimensions and an accessible name."""
    return (f'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" '
            f'width="{width}" height="{height}" viewBox="0 0 {width} {height}">\n'
            f'<title>WOLF//OVERRIDE {label}</title>\n{contents}\n</svg>\n')


def render(art: str, *options: str) -> bytes:
    """Rasterize a self-contained SVG via stdin, returning a PNG without timestamps."""
    return subprocess.run(["rsvg-convert", *options], check=True, input=art.encode(), stdout=subprocess.PIPE).stdout


def mascot(x: float, y: float, scale: float, ink: str = "", accent: str = "#3ce4ee") -> str:
    """Place the exact Icon Composer paths at visual centre (x,y) in px. Ink selects a one-colour cutout."""
    source = ElementTree.parse(MASCOT).getroot()
    groups = source.findall("{*}g")
    colours = [group.attrib["fill"] for group in groups]
    # The one-colour version punches the light plates, eye and neck stripe out of the silhouette.
    # Reject a re-layered source so a new paint layer cannot silently become a hole.
    if colours != ["#0c1526", "#dbe1ec", "#8792a7", "#3ce4ee", "#324153"]:
        fail("check the mascot layers in Wolf-mascot.svg before exporting new icons")
    layers = [" ".join(p.attrib["d"] for p in group.findall("{*}path")) for group in groups]
    if ink:
        paths = f'<path fill="{ink}" fill-rule="evenodd" d="{" ".join(layers[:4])}"/>'
    else:
        colours[3] = accent
        paths = "\n".join(f'<path fill="{colour}" d="{d}"/>' for colour, d in zip(colours, layers))
    return (f'<g id="mascot" transform="translate({x} {y}) scale({scale}) translate(-517 -497) '
            f'{groups[0].attrib["transform"]}">\n{paths}\n</g>')


def tile(size: int) -> str:
    """Draw an opaque square, with the navy field extending through the platform's corner mask."""
    field = ('<linearGradient id="field" x2="0" y2="1"><stop stop-color="#15365b"/>'
             f'<stop offset="1" stop-color="{NAVY}"/></linearGradient>'
             '<rect width="100%" height="100%" fill="url(#field)"/>')
    # The 556 px high silhouette occupies 74% of the square, clear of round launcher masks.
    return svg(size, size, field + mascot(size / 2, size / 2, size * 0.74 / 556), "icon")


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
        fail("the Android foreground reaches outside the 66 dp safe zone; check ADAPTIVE_SCALE and the master bounds")


def write_ico(destination: Path, blobs: list[bytes]) -> None:
    """Pack square PNG bytes in order into a browser or Windows ICO file.

    PNG entries keep the small browser frames compact and use the same encoding as Godot's .exe icons.
    Each ICONDIRENTRY stores 0 for a 256 px width or height, as the format requires.
    """
    offset = 6 + 16 * len(blobs)
    entries = b""
    for blob in blobs:
        width, height = struct.unpack(">II", blob[16:24])
        entries += struct.pack("<BBBBHHII", width % 256, height % 256, 0, 0, 1, 32, len(blob), offset)
        offset += len(blob)
    destination.write_bytes(struct.pack("<HHH", 0, 1, len(blobs)) + entries + b"".join(blobs))


def main() -> None:
    """Export the launchers and favicons and verify both Android foreground layers."""
    for tool in ("rsvg-convert", "magick"):
        if shutil.which(tool) is None:
            fail(f"install {tool} (librsvg and ImageMagick 7) to rebuild the app icons")

    (OUT / "mobile-icon.png").write_bytes(render(tile(1024)))
    (PUBLIC / "apple-touch-icon.png").write_bytes(render(tile(180)))
    # Render shared sizes once so the browser and launcher use identical pixels.
    frames = {size: render(tile(size)) for size in sorted(set(WINDOWS_SIZES) | set(FAVICON_SIZES))}
    (PUBLIC / "wolf-override-mark-96.png").write_bytes(frames[96])
    write_ico(PUBLIC / "favicon.ico", [frames[size] for size in FAVICON_SIZES])
    write_ico(OUT / "wolf-override.ico", [frames[size] for size in WINDOWS_SIZES])

    centre = LAYER_PX // 2
    for layer, ink in (("foreground", ""), ("monochrome", "#ffffff")):
        foreground = OUT / f"android-icon-{layer}.png"
        art = mascot(centre, centre, ADAPTIVE_SCALE, ink)
        foreground.write_bytes(render(svg(LAYER_PX, LAYER_PX, art, layer)))
        check_safe_zone(foreground)
    # Android 12 also uses this flat navy ground for the startup splash.
    field = f'<rect width="100%" height="100%" fill="{NAVY}"/>'
    (OUT / "android-icon-background.png").write_bytes(render(svg(LAYER_PX, LAYER_PX, field, "background")))

    print("Rebuilt the mobile, Android adaptive and themed, Windows and site icons.")


if __name__ == "__main__":
    main()
