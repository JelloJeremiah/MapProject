class_name LookPanel
extends PanelContainer
## The Tab menu: map, character, mood, graphics quality and look sliders. Choices are remembered.

signal map_chosen(title: String)
signal character_chosen(title: String)

## Setting name on Atmosphere: label, lowest, highest.
const SLIDERS: Dictionary[StringName, Array] = {
	&"paint": ["Paint effect", 0.0, 1.0],
	&"brush_strokes": ["Brush strokes", 0.0, 1.5],
	&"outlines": ["Outlines", 0.0, 1.0],
	&"softness": ["Shading softness", 0.02, 0.6],
	&"rim_light": ["Edge light", 0.0, 3.0],
	&"mist_amount": ["Mist", 0.0, 3.0],
	&"sun_rays": ["Sun rays", 0.0, 3.0],
	&"glow_amount": ["Glow", 0.0, 3.0],
	&"brightness": ["Brightness", 0.4, 2.0],
	&"color_grading": ["Color grading", 0.0, 2.0],
	&"reflections": ["Water reflections", 0.0, 1.0],
	&"weather_strength": ["Weather strength", 0.2, 1.5],
	&"lightning_flash": ["Lightning flashes", 0.0, 1.5],
	&"living_air": ["Leaves, birds, fireflies", 0.0, 1.5],
}

var _people: Dictionary[String, Button] = {}
var _atmosphere: Atmosphere
var _defaults: Dictionary[StringName, float] = {}
var _rows: VBoxContainer


## Call before saved choices are loaded, so Reset can return to the originals.
func remember_defaults(atmosphere: Atmosphere) -> void:
	_atmosphere = atmosphere
	for key: StringName in SLIDERS:
		_defaults[key] = atmosphere.get(key)


## Marks who is being played, after a change that did not come from this menu.
func show_character(title: String) -> void:
	if _people.has(title):
		_people[title].set_pressed_no_signal(true)


func build(maps: Array, characters: Array, current_character: String) -> void:
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	# On small windows the menu scrolls instead of running off the bottom.
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	scroll.add_child(margin)
	var fit := func() -> void:
		scroll.custom_minimum_size.y = minf(margin.get_combined_minimum_size().y, get_viewport_rect().size.y - position.y - 16.0)
		reset_size()
	margin.minimum_size_changed.connect(fit)
	get_viewport().size_changed.connect(fit)
	visibility_changed.connect(fit)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 8)
	margin.add_child(_rows)

	_add_title("Map")
	var places := GridContainer.new()
	places.columns = 2
	_rows.add_child(places)
	for title: String in maps:
		var button := Button.new()
		button.text = title
		button.custom_minimum_size.x = 170.0
		button.pressed.connect(func() -> void: map_chosen.emit(title))
		places.add_child(button)

	_add_title("Character")
	var people := GridContainer.new()
	people.columns = 2
	_rows.add_child(people)
	var only_one := ButtonGroup.new()
	for title: String in characters:
		var button := Button.new()
		button.text = title
		button.toggle_mode = true # The one being played stays pressed in.
		button.button_group = only_one
		button.button_pressed = title == current_character
		button.custom_minimum_size.x = 170.0
		button.pressed.connect(func() -> void: character_chosen.emit(title))
		people.add_child(button)
		_people[title] = button

	_add_title("Mood")
	var moods := GridContainer.new()
	moods.columns = 2
	_rows.add_child(moods)
	for index in Atmosphere.MOODS.size():
		var button := Button.new()
		button.text = Atmosphere.MOODS[index].title
		button.custom_minimum_size.x = 170.0
		button.pressed.connect(func() -> void:
			_atmosphere.set_mood(index)
			_atmosphere.save_choices())
		moods.add_child(button)

	_add_title("Weather")
	var weathers := GridContainer.new()
	weathers.columns = 2
	_rows.add_child(weathers)
	for index in Atmosphere.WEATHERS.size():
		var button := Button.new()
		button.text = Atmosphere.WEATHERS[index].title
		button.custom_minimum_size.x = 170.0
		button.pressed.connect(func() -> void:
			_atmosphere.set_weather(index)
			_atmosphere.save_choices())
		weathers.add_child(button)

	_add_title("Graphics quality")
	var levels := OptionButton.new()
	for level: String in ["Low (older computers)", "Medium", "High"]:
		levels.add_item(level)
	levels.select(_atmosphere.quality)
	levels.item_selected.connect(func(index: int) -> void:
		_atmosphere.set_quality(index as Atmosphere.Quality)
		_atmosphere.save_choices())
	_rows.add_child(levels)

	_add_title("Sound")
	for key: StringName in SoundKit.VOLUMES:
		_add_volume(key)

	_add_title("Look")
	var sliders: Dictionary[StringName, HSlider] = {}
	for key: StringName in SLIDERS:
		sliders[key] = _add_slider(key)
	var reset := Button.new()
	reset.text = "Reset look"
	reset.pressed.connect(func() -> void:
		for key: StringName in SLIDERS:
			sliders[key].value = _defaults[key])
	_rows.add_child(reset)


func _add_title(words: String) -> void:
	var label := Label.new()
	label.text = words
	label.add_theme_font_size_override("font_size", 20)
	_rows.add_child(label)


## A volume. 1 is as made. Sound keeps its own settings file, so "Reset look" leaves it alone.
func _add_volume(key: StringName) -> void:
	var slider := _add_row(SoundKit.VOLUMES[key][0], 0.0, 1.5, SoundKit.levels[key])
	slider.value_changed.connect(func(value: float) -> void: SoundKit.set_level(key, value))


func _add_slider(key: StringName) -> HSlider:
	var slider := _add_row(SLIDERS[key][0], SLIDERS[key][1], SLIDERS[key][2], _atmosphere.get(key))
	slider.value_changed.connect(func(value: float) -> void:
		_atmosphere.set(key, value)
		_atmosphere.apply()
		_atmosphere.save_choices())
	return slider


func _add_row(words: String, lowest: float, highest: float, now: float) -> HSlider:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = words
	label.custom_minimum_size.x = 190.0
	row.add_child(label)
	var slider := HSlider.new()
	slider.min_value = lowest
	slider.max_value = highest
	slider.step = 0.01
	slider.value = now
	slider.custom_minimum_size = Vector2(180.0, 24.0)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)
	_rows.add_child(row)
	return slider
