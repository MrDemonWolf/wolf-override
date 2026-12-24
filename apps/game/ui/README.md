# WOLF//OVERRIDE interface

The loading screen, title and Credits share the cover painting. Settings show Nate and W.O.L.F at the diagnostic overlook, and save pages show the lift chamber. Both use an open column beside the illustration. Pause keeps the room in view and holds the current line in the caption panel. Cyan shows focus or a live level, and amber marks the selected section or primary pause action.

Save slots, Settings and Credits share a fixed toolbar. Keep Back on the left, the page heading beside it and optional controls on the right. Settings tabs and storage or link errors stay above the scrolling rows.

## Use the shared theme

Assign [dock_console.tres](dock_console.tres) to each independent UI root. Its child controls inherit the fonts, surfaces and focus outlines. Choose a control’s `theme_type_variation` in the Inspector. Scene-level loading lets Godot import the fonts before it needs the theme on a fresh checkout.

| Control or variation | Use |
| --- | --- |
| `Button` | A menu command with normal, hover, pressed, disabled and focused states. |
| `DeleteAction` | Destructive save command. Keep the safe action first and focused. |
| `PrimaryAction` | The first action to recommend, such as Play or Continue. Its lighter fill marks it at rest; it has no cyan edge, so it never looks focused. |
| `TitleAction` | Right-hand title commands. The angled cyan frame follows keyboard and controller focus. |
| `RailAction` | A secondary command or setting in the open column. |
| `RailPrimary` | The recommended action in Pause or a confirmation. |
| `SaveAction` | First line of a [save summary](save_summary.tscn). Keep the action and checkpoint together in a single button with one accessible name. |
| `SaveSlot` | A save summary row inside the save list. Keep its resting surface quiet so focus can stand out. |
| `FrameCounter` | Live FPS reading on a dark backing. Keep it clear of the title mark and the Pause button. |
| `SettingsTab` | A selectable section in a native ButtonGroup. Amber underlines the open page. Cyan outlines keyboard or controller focus. |
| `CreditWebsite` | The primary website link in Credits. |
| `CreditResource` | A quiet, full-width detail row or license link in Credits. |
| `UtilityAction` | A compact navigation command, such as Back in the fixed toolbar. |
| `PanelSwitch` | A full-width toggle. Attach [panel_switch.gd](panel_switch.gd) to draw the moving contact and On or Off. |
| `MenuHeading`, `SecondaryText` | Screen title and supporting information. |
| `InstrumentLabel`, `MeterValue` | Amber section labels and numeric readings. Labels are 16 px: 11 pt on the shortest landscape iPhone (375 pt for 540 units), Apple's minimum. |
| `CaptionGlass` | Dark panel for a caption preview or a line held in Pause. Use the active caption size from `RoomPrompt.caption_pixels()`. |

Montserrat uses weight 500 for body text, 600 for commands and 700 for headings. The font file opens at weight 100 when used directly. Custom drawings read the theme palette with `get_theme_color("signal", "Console")`. Rich text names a token instead, as in `[color={amber}]`, and [console_rich_text.gd](console_rich_text.gd) fills in the colour. Type no colour literals in UI code; add a `Console` colour to dock_console.tres and list it here.

| Token | Use |
| --- | --- |
| `paper`, `secondary` | Main and supporting text. |
| `signal` | Instrument cyan for focus and live levels. |
| `accent` | Brand cyan (#8BE3FF) from the logo and the site accent, used for the wordmark slashes. |
| `amber` | Selected section and labels, and the creator billing. |
| `ink` | Backdrop behind the art and screw slots. |
| `face`, `recess`, `rim`, `groove` | Instrument face, recessed housings, steel edges and screws, engraved rules and switch grooves. |
| `grip_off`, `active` | A control at rest and a pressed touch control. |

## Layout and input

- Let [dock_console.gd](dock_console.gd) position the scroll area and crop the art. Keep controls inside the display safe area and allow vertical scrolling when rows exceed the available height.
- Place Back outside the scroll area on long screens. Credits show the creator and website disclosure first. A details button reveals the other attributions and license links.
- Give the focused row a tinted fill and a cyan outline. Keep the outline off resting controls so focus remains easy to track.
- Give each command one focus stop. Keep Back reachable in the same place across sections. Return focus to the command that opened the page.
- Use `OpeningTouchControls.MENU_ROW_HEIGHT` for touch menus. Preserve room for a finger on the fader track and a second finger on Pause during walking.
- State should survive the loss of color. The switch moves and displays On or Off. A fader shows its percentage. A disabled action remains labelled.
- Use the shared [repair bay cover](corridor_cover.tscn) for loading and the title so the crop and wordmark stay in place at the handoff. Keep essential text in Godot controls so it can scale independently of the painting.
- Keep the title footer below the scrolling commands and inside the safe area. The version label reads the project version in debug builds.

## Add a sound

1. Route the player to Music for score, Dialogue for voices, or Effects for room tone, mechanisms and footsteps. [The bus layout](../default_bus_layout.tres) sends all three through Master.
2. Set the player’s relative gain on its scene node. The player's audio preferences adjust the bus independently.
3. Use [mixer_fader.tscn](mixer_fader.tscn) for a labelled, accessible volume control. [opening_settings.gd](opening_settings.gd) persists levels and display preferences separately from save slots.
4. Play the sound from an `AudioStreamPlayer` (or its 2D or 3D form) in the scene tree. Every exit, from the studio card on, ends in `stop_sounds_and_quit` in [mixer_sync.gd](../audio/mixer_sync.gd), which stops every such player and waits for the mixer to release it. A sound played any other way must be stopped before the game quits, or it leaks at exit and fails the leak check in `scripts/check-game.sh`.
5. Menu rows use `MenuHover` when the pointer or keyboard focus arrives and `MenuSelect` when the row is chosen. Both sit on Effects. A page's automatic first focus stays silent.

## Check a change

Run `scripts/check-game.sh` from the repository root. Check a short landscape window, a tall phone, a tablet and a desktop through the [container renderer](../../../tools/render/README.md). Look at the normal, focused, selected and disabled states. Check that large captions wrap, that the active controls fit, and that the intended section can be reached by keyboard, controller and touch.
