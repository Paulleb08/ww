extends Node
## Autoload « GameInput » : InputMap complet (clavier/souris + manette Xbox Series X via SDL2),
## courbe de direction et retour haptique.
## Les touches sont physiques : WASD en QWERTY = ZQSD sur un clavier AZERTY.

const STICK_DEADZONE: float = 0.12
const TRIGGER_DEADZONE: float = 0.05 # gâchettes analogiques en conduite
const FIRE_DEADZONE: float = 0.3 # LT/RT à pied : évite les tirs accidentels
const STEER_EXPONENT: float = 1.6 # >1 = plus de précision autour du centre

var using_pad: bool = false
var rumble_enabled: bool = true # option du menu pause
var pad_device: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	build_input_map()


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > STICK_DEADZONE):
		using_pad = true
		pad_device = event.device
	elif event is InputEventKey or event is InputEventMouseButton:
		using_pad = false


## Courbe de sensibilité appliquée après la deadzone (déjà renormalisée par l'InputMap).
static func shape_steer(x: float) -> float:
	return signf(x) * pow(absf(x), STEER_EXPONENT)


func rumble(weak: float, strong: float, duration: float) -> void:
	if using_pad and rumble_enabled:
		Input.start_joy_vibration(pad_device, clampf(weak, 0.0, 1.0), clampf(strong, 0.0, 1.0), duration)


func build_input_map() -> void:
	# --- À pied ---
	_bind(&"move_forward", STICK_DEADZONE, [_axis(JOY_AXIS_LEFT_Y, -1.0), _key(KEY_W)])
	_bind(&"move_back", STICK_DEADZONE, [_axis(JOY_AXIS_LEFT_Y, 1.0), _key(KEY_S)])
	_bind(&"move_left", STICK_DEADZONE, [_axis(JOY_AXIS_LEFT_X, -1.0), _key(KEY_A)])
	_bind(&"move_right", STICK_DEADZONE, [_axis(JOY_AXIS_LEFT_X, 1.0), _key(KEY_D)])
	_bind(&"look_left", STICK_DEADZONE, [_axis(JOY_AXIS_RIGHT_X, -1.0)])
	_bind(&"look_right", STICK_DEADZONE, [_axis(JOY_AXIS_RIGHT_X, 1.0)])
	_bind(&"look_up", STICK_DEADZONE, [_axis(JOY_AXIS_RIGHT_Y, -1.0)])
	_bind(&"look_down", STICK_DEADZONE, [_axis(JOY_AXIS_RIGHT_Y, 1.0)])
	_bind(&"cam_center", 0.5, [_button(JOY_BUTTON_RIGHT_STICK), _mouse(MOUSE_BUTTON_MIDDLE)])
	_bind(&"aim", FIRE_DEADZONE, [_axis(JOY_AXIS_TRIGGER_LEFT, 1.0), _mouse(MOUSE_BUTTON_RIGHT)])
	_bind(&"fire", FIRE_DEADZONE, [_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0), _mouse(MOUSE_BUTTON_LEFT)])
	_bind(&"sprint", 0.5, [_button(JOY_BUTTON_A), _key(KEY_SHIFT), _key(KEY_SPACE)])
	_bind(&"cover", 0.5, [_button(JOY_BUTTON_B), _key(KEY_E)])
	_bind(&"reload", 0.5, [_button(JOY_BUTTON_X), _key(KEY_R)])
	_bind(&"weapon_next", 0.5, [_button(JOY_BUTTON_DPAD_RIGHT), _mouse(MOUSE_BUTTON_WHEEL_UP)])
	_bind(&"weapon_prev", 0.5, [_button(JOY_BUTTON_DPAD_LEFT), _mouse(MOUSE_BUTTON_WHEEL_DOWN)])
	_bind(&"interact", 0.5, [_button(JOY_BUTTON_Y), _key(KEY_F)])
	# --- En véhicule ---
	_bind(&"veh_accelerate", TRIGGER_DEADZONE, [_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0), _key(KEY_W)])
	_bind(&"veh_brake", TRIGGER_DEADZONE, [_axis(JOY_AXIS_TRIGGER_LEFT, 1.0), _key(KEY_S)])
	_bind(&"veh_steer_left", STICK_DEADZONE, [_axis(JOY_AXIS_LEFT_X, -1.0), _key(KEY_A)])
	_bind(&"veh_steer_right", STICK_DEADZONE, [_axis(JOY_AXIS_LEFT_X, 1.0), _key(KEY_D)])
	_bind(&"veh_handbrake", 0.5, [_button(JOY_BUTTON_A), _key(KEY_SPACE)])
	_bind(&"veh_radio", 0.5, [_button(JOY_BUTTON_X), _key(KEY_R)]) # consommé par la radio (Jalon 3)
	_bind(&"veh_cinecam", 0.5, [_button(JOY_BUTTON_B), _key(KEY_C)])
	# --- Téléphone et menus ---
	_bind(&"pause", 0.5, [_button(JOY_BUTTON_START), _key(KEY_ESCAPE)])
	_bind(&"phone_up", 0.5, [_button(JOY_BUTTON_DPAD_UP), _key(KEY_UP)]) # ouvre le téléphone
	_bind(&"phone_down", 0.5, [_button(JOY_BUTTON_DPAD_DOWN), _key(KEY_DOWN)])
	_bind(&"phone_ok", 0.5, [_button(JOY_BUTTON_A), _key(KEY_ENTER)])
	_bind(&"phone_back", 0.5, [_button(JOY_BUTTON_B), _key(KEY_BACKSPACE)])
	# Menus (Control + focus) : croix, stick gauche, A/B en plus des flèches/Entrée/Échap par défaut.
	_extend(&"ui_up", [_button(JOY_BUTTON_DPAD_UP), _axis(JOY_AXIS_LEFT_Y, -1.0)])
	_extend(&"ui_down", [_button(JOY_BUTTON_DPAD_DOWN), _axis(JOY_AXIS_LEFT_Y, 1.0)])
	_extend(&"ui_left", [_button(JOY_BUTTON_DPAD_LEFT), _axis(JOY_AXIS_LEFT_X, -1.0)])
	_extend(&"ui_right", [_button(JOY_BUTTON_DPAD_RIGHT), _axis(JOY_AXIS_LEFT_X, 1.0)])
	_extend(&"ui_accept", [_button(JOY_BUTTON_A)])
	_extend(&"ui_cancel", [_button(JOY_BUTTON_B)])
	_bind(&"switch", 0.5, [_button(JOY_BUTTON_DPAD_DOWN), _key(KEY_TAB)]) # maintenir : roue des personnages
	# --- Debug (clavier seulement) ---
	_bind(&"debug_weather", 0.5, [_key(KEY_F6)])
	_bind(&"debug_time", 0.5, [_key(KEY_F7)])
	_bind(&"debug_teleport", 0.5, [_key(KEY_F8)])


func _bind(action: StringName, deadzone: float, events: Array) -> void:
	if InputMap.has_action(action):
		InputMap.erase_action(action)
	InputMap.add_action(action, deadzone)
	for event: InputEvent in events:
		InputMap.action_add_event(action, event)


func _extend(action: StringName, events: Array) -> void:
	for event: InputEvent in events:
		if not InputMap.action_has_event(action, event):
			InputMap.action_add_event(action, event)


func _axis(axis: JoyAxis, direction: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.device = -1 # toutes les manettes
	e.axis = axis
	e.axis_value = direction
	return e


func _button(button: JoyButton) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.device = -1
	e.button_index = button
	return e


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	return e


func _mouse(button: MouseButton) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = button
	return e
