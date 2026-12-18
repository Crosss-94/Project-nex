class_name CharacterAppearance
extends Resource

@export var gender: String = "male"
@export var skin_color: Color = Color("#F4C9A8")
@export var face_style: String = "expressive"
@export var eye_style: String = "classic"
@export var eye_color: Color = Color("#2E78C8")
@export var hair_style: String = "messy_short"
@export var hair_color: Color = Color("#222430")
@export var top_style: String = "hoodie"
@export var top_color: Color = Color("#2D426E")
@export var bottom_style: String = "jeans"
@export var bottom_color: Color = Color("#3A547C")
@export var shoe_style: String = "nike_dunk"
@export var shoe_color: Color = Color("#F2F4F8")
@export var dunk_base_color: Color = Color("#F2F4F8")
@export var dunk_overlay_color: Color = Color("#1E2028")
@export var dunk_swoosh_color: Color = Color("#1E2028")
@export var dunk_sole_color: Color = Color("#1E2028")
@export var backpack_color: Color = Color("#365688")


func get_shoe_display_name() -> String:
	match shoe_style:
		"nike_dunk":
			return "Nike Dunk"
		"urban_runner":
			return "zapatillas Runner"
		"canvas_high":
			return "zapatillas de lona"
		"retro_skate":
			return "zapatillas Retro Skate"
		_:
			return "zapatillas"


func to_dict() -> Dictionary:
	return {
		"gender": gender,
		"skin_color": skin_color.to_html(false),
		"face_style": face_style,
		"eye_style": eye_style,
		"eye_color": eye_color.to_html(false),
		"hair_style": hair_style,
		"hair_color": hair_color.to_html(false),
		"top_style": top_style,
		"top_color": top_color.to_html(false),
		"bottom_style": bottom_style,
		"bottom_color": bottom_color.to_html(false),
		"shoe_style": shoe_style,
		"shoe_color": shoe_color.to_html(false),
		"dunk_base_color": dunk_base_color.to_html(false),
		"dunk_overlay_color": dunk_overlay_color.to_html(false),
		"dunk_swoosh_color": dunk_swoosh_color.to_html(false),
		"dunk_sole_color": dunk_sole_color.to_html(false),
		"backpack_color": backpack_color.to_html(false),
	}


static func from_dict(data: Dictionary) -> CharacterAppearance:
	var app: CharacterAppearance = CharacterAppearance.new()
	app.gender = str(data.get("gender", "male"))
	app.skin_color = Color(str(data.get("skin_color", "#F4C9A8")))
	app.face_style = str(data.get("face_style", "expressive"))
	app.eye_style = str(data.get("eye_style", "classic"))
	app.eye_color = Color(str(data.get("eye_color", "#2E78C8")))
	app.hair_style = str(data.get("hair_style", "messy_short"))
	app.hair_color = Color(str(data.get("hair_color", "#222430")))
	app.top_style = str(data.get("top_style", "hoodie"))
	app.top_color = Color(str(data.get("top_color", "#2D426E")))
	app.bottom_style = str(data.get("bottom_style", "jeans"))
	app.bottom_color = Color(str(data.get("bottom_color", "#3A547C")))
	app.shoe_style = str(data.get("shoe_style", "nike_dunk"))
	app.shoe_color = Color(str(data.get("shoe_color", "#F2F4F8")))
	app.dunk_base_color = Color(str(data.get("dunk_base_color", "#F2F4F8")))
	app.dunk_overlay_color = Color(str(data.get("dunk_overlay_color", "#1E2028")))
	app.dunk_swoosh_color = Color(str(data.get("dunk_swoosh_color", "#1E2028")))
	app.dunk_sole_color = Color(str(data.get("dunk_sole_color", "#1E2028")))
	app.backpack_color = Color(str(data.get("backpack_color", "#365688")))
	return app
