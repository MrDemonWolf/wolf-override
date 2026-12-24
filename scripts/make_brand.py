#!/usr/bin/env python3
"""Rebuild WOLF//OVERRIDE logos, icons, covers and sharing images from the game's three masters.

Usage: python3 scripts/make_brand.py [--store-dir PATH | --web-previews-only]
Needs rsvg-convert and ImageMagick 7 on PATH. No environment variables.
Store exports are optional, outside the website. Gameplay originals come from tools/render separately.
"""

import argparse
import base64
import subprocess
from pathlib import Path
from xml.etree import ElementTree

import make_app_icons as icons
from make_app_icons import NAVY, OUT, PUBLIC, ROOT, mascot, render, svg

PRESS = PUBLIC / "press"
ART = ROOT / "art/press"
# (lettering, eye and slashes, single ink). The light-ground cyan is for the logo only.
COLOURS = {
    "for-dark-bg": ("#f7f9fc", "#3ce4ee", ""),
    "for-light-bg": (NAVY, "#00aced", ""),
    "mono-navy": (NAVY, NAVY, NAVY),
    "mono-white": ("#ffffff", "#ffffff", "#ffffff"),
}


def wordmark(style: str, x: float, y: float, width: float, horizontal: bool = False) -> str:
    """Position the two original lines by top left and width in px. Headers set them on one line."""
    text, cyan, _ = COLOURS[style]
    master = ElementTree.parse(ART / "wordmark.svg").getroot()
    lines = master.findall("{*}g")
    # On one line, WOLF// is 632 units wide, followed by a 4-unit optical gap and OVERRIDE.
    if horizontal:
        lines[0].set("transform", "translate(0 4)")
        lines[1].set("transform", "translate(636 4)")
    for line in lines:
        line.set("fill", text)
    lines[0].find("*[@id='slashes']").set("fill", cyan)
    ElementTree.register_namespace("", "http://www.w3.org/2000/svg")
    paths = "\n".join(ElementTree.tostring(line, encoding="unicode").strip() for line in lines)
    scale = width / (1440 if horizontal else 812)
    return f'<g id="title" fill-rule="evenodd" transform="translate({x} {y}) scale({scale})">\n{paths}\n</g>'


def logos() -> None:
    """Keep the established SVG addresses, PNG canvas sizes and the shared wordmark artwork."""
    for style, (_, accent, ink) in COLOURS.items():
        layouts = {
            "mark": (512, 512, mascot(256, 256, 0.81, ink, accent)),
            "wordmark": (1624, 532, wordmark(style, 0, 0, 1624)),
            "stacked": (1500, 1000, mascot(750, 270, 0.86, ink, accent)
                        + wordmark(style, 110, 550, 1280)),
            "horizontal": (1620, 320, mascot(139, 160, 0.458, ink, accent)
                           + wordmark(style, 292, 108, 1304, True)),
        }
        for name, (width, height, layers) in layouts.items():
            prefix = PUBLIC / "brand" / f"wolf-override-{name}"
            filename = Path(f"{prefix}-{style}.svg")
            if name == "mark" and style == "for-dark-bg":
                filename = PUBLIC / "wolf-override-mark.svg"
            vector = svg(width, height, layers, name)
            filename.write_text(vector, encoding="utf-8")
            size = "512" if name == "mark" else f"{width}x{height}"
            if name == "horizontal":
                # Fit the header's wider viewBox inside the established 3:1 PNG, without stretching.
                size = "1200x400"
                vector = svg(1200, 400, f'<g transform="translate(0 81.4815) scale(0.74074074)">{layers}</g>', name)
            Path(f"{prefix}-{size}-{style}.png").write_bytes(render(vector))

    # Startup and title share the mascot-free dark-background wordmark with the press kit.
    (OUT / "game-wordmark.png").write_bytes(
        (PUBLIC / "brand" / "wolf-override-wordmark-1624x532-for-dark-bg.png").read_bytes()
    )


def encode(data: bytes, fmt: str) -> bytes:
    """Encode an opaque JPEG or a Google Play RGB/RGBA PNG without variable export dates."""
    return subprocess.run(["magick", "-", "-strip", "-depth", "8", "-sampling-factor", "4:4:4",
                           "-quality", "95", "-define", "png:exclude-chunks=date,time", f"{fmt}:-"],
                          input=data, check=True, stdout=subprocess.PIPE).stdout


def covers(store: Path | None) -> None:
    """Frame the current unlettered game art for each destination. Coordinates are output pixels."""
    # JPEG keeps the editable SVG portable across tools without WebP-in-SVG support.
    scene = encode((OUT / "title-bay.png").read_bytes(), "jpeg")
    uri = "data:image/jpeg;base64," + base64.b64encode(scene).decode()

    def wide(width: int, height: int, top: float) -> str:
        """Fill a wide canvas, keeping the artwork centred and both characters inside the frame."""
        photo = (f'<image id="corridor" width="{width}" height="{height}" '
                 f'preserveAspectRatio="xMidYMid slice" xlink:href="{uri}"/>')
        title = wordmark("for-dark-bg", width * 0.61, height * top, width * 0.33)
        return svg(width, height, photo + "\n" + title, "key art")

    # Leave space below the creator title for an episode name. Social cards use a centred title.
    creator = wide(1280, 720, 0.30)
    (PRESS / "rescue-crew-thumbnail.svg").write_text(creator, encoding="utf-8")
    (PRESS / "rescue-crew-thumbnail.jpg").write_bytes(encode(render(creator), "jpeg"))
    social = wide(1200, 630, 0.373)
    (PRESS / "wolf-override-social-cover.jpg").write_bytes(encode(render(social), "jpeg"))

    # Crop the pair below the wordmark. Fades join the painting to the navy margins.
    portrait = (f'<rect width="1200" height="1600" fill="#071320"/>'
                f'<image id="corridor" y="340" width="2020" height="1137" xlink:href="{uri}"/>'
                '<linearGradient id="shade" x2="0" y2="1"><stop stop-color="#071320"/>'
                '<stop offset="0.16" stop-color="#071320" stop-opacity="0"/>'
                '<stop offset="0.83" stop-color="#071320" stop-opacity="0"/>'
                '<stop offset="1" stop-color="#071320"/></linearGradient>'
                '<rect y="340" width="1200" height="1137" fill="url(#shade)"/>'
                + wordmark("for-dark-bg", 110, 72, 980))
    cover = encode(render(svg(1200, 1600, portrait, "cover")), "jpeg")
    if len(cover) >= 3_000_000:
        raise ValueError("The category cover must fit IGDB's 3 MB limit")
    (ART / "wolf-override-cover.jpg").write_bytes(cover)
    if store:
        store.mkdir(parents=True, exist_ok=True)
        (store / "wolf-override-artwork.jpg").write_bytes(scene)
        (store / "wolf-override-github-1280x640.jpg").write_bytes(encode(render(wide(1280, 640, 0.365)), "jpeg"))
        (store / "wolf-override-play-feature-1024x500.png").write_bytes(encode(render(wide(1024, 500, 0.36)), "PNG24"))
        (store / "wolf-override-play-icon-512.png").write_bytes(encode(render(icons.tile(512)), "PNG32"))


def web_previews() -> None:
    """Write small static WebPs beside the original press assets using widths in pixels."""
    def resize(source: Path, destination: Path, width: int) -> None:
        """Scale a press original to the requested width, preserving its aspect ratio and stripping metadata."""
        subprocess.run(["magick", str(source), "-resize", str(width), "-strip",
                        "-quality", "82", str(destination)], check=True)

    # 320 px covers the four-up strip on high-density displays. The main view fills
    # up to about 768 CSS px, so supply that width and a double-density version.
    for name in ("workshop-opening", "charging-bay", "bay-door", "workshop-radio"):
        for width in (320, 768, 1536):
            resize(PRESS / f"{name}.jpg", PRESS / f"{name}-{width}.webp", width)

    resize(ART / "wolf-override-cover.jpg", PRESS / "wolf-override-category-cover-480.webp", 480)
    for width in (640, 1024, 1672):
        resize(OUT / "title-bay.png", PUBLIC / f"repair-bay-key-art-{width}.webp", width)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--store-dir", type=Path, help="Also write the Play, IGDB and GitHub images here.")
    mode.add_argument("--web-previews-only", action="store_true", help="Resize existing art for the landing gallery and press card.")
    args = parser.parse_args()
    if not args.web_previews_only:
        icons.main()
        logos()
        covers(args.store_dir)
        print("Rebuilt the game title, logo library, portrait, creator artwork and link previews.")
    web_previews()
    print("Rebuilt the landing gallery and press card previews.")
