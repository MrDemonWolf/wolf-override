#!/usr/bin/env python3
"""Export layered opening props. Usage: python3 scripts/export_prop_art.py [field-kit|charging-stall].
Requires ImageMagick 7 on PATH. Reads the OpenRaster masters in art/props; writes only the game PNGs
and, for the field kit, the AtlasTexture resources that cut each part out of its atlas.
No environment variables.
"""

import argparse
import shutil
import subprocess
import tempfile
import xml.etree.ElementTree as ET
from pathlib import Path
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
SOURCES = ROOT / "art" / "props"
SPRITES = ROOT / "apps" / "game" / "assets" / "props"

# Each field-kit cel has a fixed crop in the artist's 595×515 assembly canvas, a padded
# destination in the double-size working atlas, and the AtlasTexture that field_kit.tscn draws
# it from. Overlap at the hinges is deliberate. This table is the only home of the layout.
KIT_CELS = [
    ("Raised lid and hinges", "595x263+0+0", "+20+20", "field-kit-lid"),
    ("Tool tray and sockets", "595x124+0+258", "+20+302", "field-kit-tray"),
    ("Case front and catches", "595x136+0+379", "+20+450", "field-kit-front"),
    ("Closed case and carrying handle", "595x394+0+121", "+654+20", "field-kit-closed"),
    ("Digital dossier portrait insert", "110x138+0+0", "+1288+20", "field-kit-portrait"),
]
# The working atlas, and the factor it shrinks by for the game's field-kit.png.
KIT_ATLAS = (1440, 624)
KIT_SHRINK = 2


def pixels(size):
    """Start a transparent image of the requested width and height in ImageMagick geometry."""
    return ["-size", size, "xc:none"]


def paint(archive, node, size, scratch):
    """Compose a layer or group in its local coordinate space, back to front, using normal alpha."""
    if node.get("composite-op", "svg:src-over") != "svg:src-over":
        raise ValueError(f"Use normal blending on {node.get('name')!r} before exporting")
    if node.tag == "layer":
        member = node.attrib["src"]
        # Editors can use the same basename in different subdirectories. Use the archive's
        # unique member offset for the local file, without extracting paths from the document.
        path = scratch / f"{archive.getinfo(member).header_offset}.png"
        path.write_bytes(archive.read(member))
        args = [str(path), "+repage"]
    elif node.tag == "stack":
        args = pixels(size)
        for child in reversed(node):
            if child.get("visibility", "visible") == "hidden":
                continue
            args.extend(place(archive, child, size, scratch))
    else:
        raise ValueError(f"Unsupported OpenRaster element {node.tag!r}")
    opacity = float(node.get("opacity", "1"))
    if opacity != 1:
        args += ["-alpha", "set", "-channel", "A", "-evaluate", "multiply", str(opacity), "+channel"]
    return args


def place(archive, node, size, scratch):
    """Place a cel at the offset saved by the editor, including when it trims transparent edges."""
    at = f"{int(node.get('x', 0)):+d}{int(node.get('y', 0)):+d}"
    return ["(", *paint(archive, node, size, scratch), ")", "-geometry", at, "-composite"]


def kit_region(crop, dest):
    """Return a cel's (x, y, width, height) in game atlas pixels: its destination and crop size, shrunk."""
    width, height = (int(n) for n in crop.split("+")[0].split("x"))
    x, y = (int(n) for n in dest.lstrip("+").split("+"))
    return tuple(n / KIT_SHRINK for n in (x, y, width, height))


def write_kit_regions():
    """Write one Godot AtlasTexture per field-kit cel, cut from field-kit.png. Needs no ImageMagick."""
    for _label, crop, dest, resource in KIT_CELS:
        region = ", ".join(f"{n:g}" for n in kit_region(crop, dest))
        (SPRITES / f"{resource}.tres").write_text(
            '[gd_resource type="AtlasTexture" format=3]\n\n'
            '[ext_resource type="Texture2D" path="res://assets/props/field-kit.png" id="atlas"]\n\n'
            f'[resource]\natlas = ExtResource("atlas")\nregion = Rect2({region})\n'
        )
        print(f"Exported {resource}.tres")


def export_prop(name, scratch):
    """Rebuild a runtime atlas or aligned plate pair from uniquely named top-level artwork."""
    with ZipFile(SOURCES / f"{name}.ora") as archive:
        doc = ET.fromstring(archive.read("stack.xml"))
        size = f"{doc.attrib['w']}x{doc.attrib['h']}"
        stack = doc.find("stack")
        layers = {child.attrib["name"]: child for child in stack}
        if len(layers) != len(stack):
            raise ValueError(f"Use distinct top-level layer names in {name}.ora")

        def cel(label):
            # Hidden alternate poses still export. Individual children of a group retain visibility.
            return [*pixels(size), *place(archive, layers[label], size, scratch)]

        if name == "field-kit":
            width, height = KIT_ATLAS
            args = pixels(f"{width}x{height}")
            for label, crop, dest, _resource in KIT_CELS:
                args += ["(", *cel(label), "-crop", crop, "+repage", ")", "-geometry", dest, "-composite"]
            shrunk = f"{width // KIT_SHRINK}x{height // KIT_SHRINK}!"
            outputs = {"field-kit.png": [*args, "-filter", "Lanczos", "-resize", shrunk]}
        else:
            outputs = {
                "charging-stall-interior.png": cel("Interior"),
                "charging-stall-front.png": cel("Service side"),
            }
        for filename, args in outputs.items():
            subprocess.run(["magick", *args, "-strip", f"PNG32:{scratch / filename}"], check=True)
        for filename in outputs:
            shutil.copyfile(scratch / filename, SPRITES / filename)
            print(f"Exported {filename}")
        if name == "field-kit":
            write_kit_regions()


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("prop", nargs="?", choices=["charging-stall", "field-kit"])
    selected = parser.parse_args().prop
    with tempfile.TemporaryDirectory() as work:
        for prop in [selected] if selected else ["charging-stall", "field-kit"]:
            export_prop(prop, Path(work))
