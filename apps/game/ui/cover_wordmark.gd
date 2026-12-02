extends RichTextLabel
## The two-line WOLF//OVERRIDE title used on the title menu and in the charging bay.
## The scene holds the plain words; this paints the two slashes in the brand accent
## (Console/colors/accent in dock_console.tres, the logo's #8BE3FF), so the colour has one source.


## Wrap each "//" in a colour tag once, when the label first enters the tree.
func _ready() -> void:
	var accent := get_theme_color("accent", "Console").to_html(false)
	text = text.replace("//", "[color=#%s]//[/color]" % accent)
