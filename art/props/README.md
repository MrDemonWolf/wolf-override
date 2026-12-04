# Charging bay artwork

The editable paintings for the opening live here. Godot loads the exported transparent PNGs from `apps/game/assets/props/`.

| Prop | Working file | What you can change |
| --- | --- | --- |
| Charging cage | [charging-stall.ora](charging-stall.ora) | Open the **Interior** and **Service side** groups to edit the steel, deck and fittings on either side of WOLF. The Service side group keeps the previous frame under the registered repaint. The front and rear glazing and the left-hand rolling grille are drawn in the [stall assembly](../../apps/game/scenes/charging_stall.gd). |
| Engineer’s toolbox | [field-kit.ora](field-kit.ora) | Edit the lid, tool tray, catches, closed case and identification portrait. Toggle the closed-case layer to preview that pose. The [kit scene](../../apps/game/scenes/field_kit.tscn) places each part and the reader in the bay. |
| Digital file | [Reader housing](../../apps/game/assets/props/service-slate.svg) and [record screen](../../apps/game/assets/props/target-file.svg) | Edit the bezel, tab and record fields in the named SVG groups. Godot imports these files directly. |

The fixed panes use the sight lines of [Troax framed observation panels](https://www.troax.com/us/product/panel-st-pc/). The gate follows the guides, bottom bar and overhead coil of a [Cornell rolling grille](https://www.cornelliron.com/architect-tools-and-resources/industry-glossary).

## Put a change in the game

1. Open the `.ora` in Krita or another OpenRaster editor. Keep the canvas size, top-level layer names and normal blending. Cage details can be painted on new layers inside either group.
2. Save the working file. From the repository root, run one of these commands with Python 3 and ImageMagick 7 on your path.

   ```sh
   python3 scripts/export_prop_art.py field-kit
   python3 scripts/export_prop_art.py charging-stall
   ```

3. Include the edited source and everything the export wrote in the change: the PNGs and, for the kit, one `.tres` region per part. The part layout lives only in `KIT_CELS` in the export script. Check the open kit, selected record, closed cage and raised gate at phone size with the [container renderer](../../tools/render/README.md).
