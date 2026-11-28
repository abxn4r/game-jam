class_name UIKit
extends RefCounted
## Fonts and label helpers so every screen shares one look (plan section 20):
## Lilita One for numbers and cards, VT323 for VHS text, Rubik for captions.

const INK := Color("#14121F")
const YELLOW := Color("#FFD23F")
const PAPER := Color("#F3EBC8")

static var _fonts: Dictionary = {}


static func font(which: String) -> Font:
	if _fonts.has(which):
		return _fonts[which]
	var path: String = {"display": "res://assets/fonts/LilitaOne-Regular.ttf", "vhs": "res://assets/fonts/VT323-Regular.ttf", "body": "res://assets/fonts/Rubik.ttf"}.get(which, "")
	var f: Font = null
	if ResourceLoader.exists(path):
		f = load(path)
		if which == "body":
			var fv := FontVariation.new()
			fv.base_font = f
			fv.variation_opentype = {"wght": 800}
			f = fv
	_fonts[which] = f
	return f


static func label(text: String, size: int, color: Color = Color.WHITE, which: String = "display", outline: int = 10) -> Label:
	var l := Label.new()
	l.text = text
	var s := LabelSettings.new()
	var f := font(which)
	if f:
		s.font = f
	s.font_size = size
	s.font_color = color
	s.outline_size = outline
	s.outline_color = INK
	s.shadow_size = 0
	l.label_settings = s
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func panel(color: Color, radius: int = 18, border: Color = INK, border_w: int = 5) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb


static func pop(c: Control, from_scale: float = 1.35, seconds: float = 0.22) -> void:
	c.pivot_offset = c.size * 0.5
	c.scale = Vector2.ONE * from_scale
	var tw := c.create_tween()
	tw.tween_property(c, "scale", Vector2.ONE, seconds).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
