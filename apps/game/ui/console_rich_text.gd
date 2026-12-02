extends RichTextLabel
## Rich text whose BBCode names Console theme colours instead of typing them, so each colour has
## one source: Console/colors in dock_console.tres, listed in ui/README.md. Write a token such as
## `[color={accent}]` in the scene's text; when the label first enters the tree, and can read its
## theme, every `{token}` becomes that colour as #rrggbb. The cover wordmark paints its slashes
## this way and the credit roll its headings. A token the theme lacks is reported with
## push_error, which fails scripts/check-game.sh, and left in the text.

## A Console colour token in braces, such as {amber}: lower-case letters and underscores.
const TOKEN := "\\{([a-z_]+)\\}"


## Replace every colour token once. Text without tokens is left as it is.
func _ready() -> void:
	var colours := {}
	for found in RegEx.create_from_string(TOKEN).search_all(text):
		var token := found.get_string(1)
		if has_theme_color(token, "Console"):
			colours[token] = "#" + get_theme_color(token, "Console").to_html(false)
		else:
			push_error("%s names {%s}, which is not a Console colour in ui/dock_console.tres" % [name, token])
	text = text.format(colours)
