class_name GameMenu
extends CanvasLayer
## Écran titre et menu pause (Start / Échap), entièrement navigables à la manette : croix ou stick
## pour se déplacer, A pour valider, B pour revenir. Le jeu est en pause tant qu'un menu est ouvert.

signal new_game
signal continue_game

var missions: Missions
var page: String = ""

var _title: Label
var _text: Label
var _buttons: VBoxContainer
var _volume: int = 5 # paliers de 20 %


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10
	var shade := ColorRect.new()
	shade.color = Color(0.0, 0.0, 0.0, 0.55)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(860.0, 0.0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.07, 0.08, 0.92)
	style.set_content_margin_all(32.0)
	style.set_corner_radius_all(8)
	panel.add_theme_stylebox_override(&"panel", style)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 14)
	panel.add_child(box)
	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override(&"font_size", 54)
	_title.add_theme_color_override(&"font_color", Color(0.95, 0.75, 0.2))
	box.add_child(_title)
	_text = Label.new()
	_text.add_theme_font_size_override(&"font_size", 22)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_text)
	_buttons = VBoxContainer.new()
	_buttons.add_theme_constant_override(&"separation", 8)
	box.add_child(_buttons)
	visible = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause"):
		if page == "pause" or page == "missions":
			close()
		elif page == "":
			show_page("pause")
		get_viewport().set_input_as_handled()
	elif visible and event.is_action_pressed(&"ui_cancel"):
		if page == "missions":
			show_page("pause")
		elif page == "pause":
			close()
		get_viewport().set_input_as_handled()


func show_page(p: String) -> void:
	page = p
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for b: Node in _buttons.get_children():
		_buttons.remove_child(b)
		b.queue_free()
	_text.text = ""
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	match p:
		"title":
			_title.text = "HEXAGONE"
			_text.text = "De la Loire à la Seine"
			_add("Nouvelle partie", func() -> void:
				close()
				new_game.emit())
			var cont := _add("Continuer", func() -> void:
				close()
				continue_game.emit())
			cont.disabled = not Missions.has_save(missions.save_path)
			_add("Quitter", get_tree().quit)
		"pause":
			_title.text = "PAUSE"
			_text.text = "%s €   ·   Histoire %d / %d   ·   Boulots %d" % [Hud._thousands(missions.money), missions.done.size(), missions.story.size(), missions.jobs_done]
			_add("Reprendre", close)
			_add("Missions", show_page.bind("missions"))
			var gfx := _add(_quality_label(), Callable())
			gfx.pressed.connect(func() -> void:
				missions.world.day_night.set_quality((DayNight.quality + 1) % DayNight.QUALITY_NAMES.size())
				gfx.text = _quality_label())
			var rumble := _add(_rumble_label(), Callable())
			rumble.pressed.connect(func() -> void:
				GameInput.rumble_enabled = not GameInput.rumble_enabled
				rumble.text = _rumble_label())
			var volume := _add(_volume_label(), Callable())
			volume.pressed.connect(func() -> void:
				_cycle_volume()
				volume.text = _volume_label())
			_add("Sauvegarder", func() -> void:
				_text.text = "Partie sauvegardée." if missions.active.is_empty() and missions.save_game() else "Impossible pendant une mission.")
			_add("Quitter le jeu", get_tree().quit)
		"missions":
			_title.text = "MISSIONS"
			var lines := PackedStringArray()
			for h: int in [0, 1, 2, MissionData.TRIO]: # avancement par héros, puis missions communes
				var parts := PackedStringArray()
				for mission: Dictionary in missions.story:
					if int(mission["hero"]) == h:
						var next: bool = missions.next_mission(maxi(h, 0)) == mission
						parts.append((("✓ " if missions.done.has(mission["title"]) else ("▶ " if next else "· ")) + String(mission["title"])).replace(" ", "\u00a0"))
				lines.append("%s\n%s" % ["ENSEMBLE" if h < 0 else String(Heroes.LIST[h]["name"]).to_upper(), "   ".join(parts)])
			_text.text = "\n".join(lines)
			_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			_add("Retour", show_page.bind("pause"))
	for b: Node in _buttons.get_children():
		if not (b as Button).disabled:
			_focus.call_deferred(b)
			break


## Différé (le bouton doit être dans l'arbre) ; ignoré si la page a changé entre-temps.
func _focus(b: Button) -> void:
	if is_instance_valid(b) and b.is_inside_tree():
		b.grab_focus()


func close() -> void:
	page = ""
	visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _add(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override(&"font_size", 26)
	b.custom_minimum_size.y = 48.0
	if action.is_valid():
		b.pressed.connect(action)
	_buttons.add_child(b)
	return b


func _quality_label() -> String:
	return "Graphismes : " + DayNight.QUALITY_NAMES[DayNight.quality]


func _rumble_label() -> String:
	return "Vibrations : " + ("oui" if GameInput.rumble_enabled else "non")


func _volume_label() -> String:
	return "Volume : %d %%" % (_volume * 20)


func _cycle_volume() -> void:
	_volume = 5 if _volume == 0 else _volume - 1
	AudioServer.set_bus_mute(0, _volume == 0)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(_volume / 5.0, 0.01)))
