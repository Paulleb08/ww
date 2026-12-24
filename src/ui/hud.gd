class_name Hud
extends CanvasLayer
## HUD façon GTA IV : radar et jauges santé/gilet en bas à gauche, argent, étoiles et arme en haut
## à droite, vitesse/lieu/heure en bas à droite, objectif et sous-titres en bas au centre, chrono et
## bandeaux au centre, téléphone (croix haut).

var world: World
var player: Player
var police: Police
var radio: Radio
var missions: Missions
var phone: Phone
var radar: Radar
var switcher: Switcher

var _info: Label
var _top: Label
var _stars: Label
var _banner: Label
var _sub_banner: Label
var _toast: Label
var _subtitle: Label
var _objective: Label
var _timer: Label
var _crosshair: Label
var _banner_time: float = 0.0
var _toast_time: float = 0.0
var _lines: Array[Array] = [] # [qui, texte, durée]
var _line_time: float = 0.0
var _station: int = -2
var _news_time: float = 20.0


func _ready() -> void:
	_info = _label(22, HORIZONTAL_ALIGNMENT_RIGHT, VERTICAL_ALIGNMENT_BOTTOM, Vector4(32.0, 32.0, -32.0, -32.0))
	_top = _label(24, HORIZONTAL_ALIGNMENT_RIGHT, VERTICAL_ALIGNMENT_TOP, Vector4(32.0, 24.0, -32.0, 0.0))
	_stars = _label(30, HORIZONTAL_ALIGNMENT_RIGHT, VERTICAL_ALIGNMENT_TOP, Vector4(32.0, 92.0, -32.0, 0.0))
	_stars.add_theme_color_override(&"font_color", Color(1.0, 0.85, 0.3))
	_banner = _label(72, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, Vector4(0.0, 0.0, 0.0, -80.0))
	_banner.add_theme_color_override(&"font_color", Color(0.95, 0.75, 0.2))
	_sub_banner = _label(28, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, Vector4(0.0, 40.0, 0.0, 0.0))
	_toast = _label(22, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_TOP, Vector4(0.0, 40.0, 0.0, 0.0))
	_timer = _label(40, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_TOP, Vector4(0.0, 80.0, 0.0, 0.0))
	_subtitle = _label(26, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_BOTTOM, Vector4(420.0, 0.0, -420.0, -120.0))
	_objective = _label(24, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_BOTTOM, Vector4(420.0, 0.0, -420.0, -60.0))
	_objective.add_theme_color_override(&"font_color", Color(1.0, 0.9, 0.55))
	for l: Label in [_subtitle, _objective]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_crosshair = _label(22, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, Vector4.ZERO)
	_crosshair.text = "+"
	radar = Radar.new()
	radar.hud = self
	add_child(radar)
	phone = Phone.new()
	phone.hud = self
	add_child(phone)
	switcher = Switcher.new()
	switcher.hud = self
	add_child(switcher)


func banner(title: String, duration: float, sub: String = "") -> void:
	_banner.text = title
	_sub_banner.text = sub
	_banner_time = duration


func say(who: String, text: String, duration: float) -> void:
	_lines.append([who, text, duration])


func toast(text: String, duration: float) -> void:
	_toast.text = text
	_toast_time = duration


func _process(delta: float) -> void:
	_banner_time -= delta
	_banner.visible = _banner_time > 0.0
	_sub_banner.visible = _banner.visible
	_toast_time -= delta
	_toast.visible = _toast_time > 0.0
	_line_time -= delta
	if _line_time <= 0.0:
		_subtitle.text = ""
		if not _lines.is_empty():
			var l: Array = _lines.pop_front()
			_subtitle.text = "%s : %s" % [l[0], l[1]]
			_line_time = l[2]
	if radio.station != _station:
		_station = radio.station
		toast(radio.station_name(), 3.0 if player.vehicle != null else 0.0)
	if radio.station >= 0 and missions.active.is_empty():
		_news_time -= delta
		if _news_time <= 0.0:
			_news_time = 70.0
			var line := radio.news()
			say(Radio.STATIONS[radio.station]["name"], line, 2.0 + line.length() * 0.05)

	_objective.text = missions.objective
	_timer.visible = missions.time_left >= 0.0
	_timer.text = "%d:%02d" % [floori(missions.time_left / 60.0), int(missions.time_left) % 60]
	_stars.text = "★".repeat(police.level) + "☆".repeat(5 - police.level) + "\n" + police.tier_name()
	_stars.modulate.a = 1.0 if police.seen or police.level == 0 or fmod(Time.get_ticks_msec() / 400.0, 2.0) < 1.0 else 0.35 # clignote hors de vue
	var top := "%s   %s €" % [Heroes.LIST[player.hero]["name"], _thousands(missions.money)]
	_top.modulate = (Heroes.LIST[player.hero]["color"] as Color).lerp(Color.WHITE, 0.45)
	var v := player.vehicle
	if v == null:
		var i := player.weapon_index
		var w: Dictionary = Player.WEAPONS[i]
		top += "\n" + str(w["name"]) + ("" if int(w["mag"]) == 0 else "   %d / %d" % [player.mag[i], player.reserve[i]])
	_top.text = top
	var dn := world.day_night
	_info.text = "%s   %02d:%02d%s" % [world.zone_name(player.global_position), int(dn.hour), int(fmod(dn.hour, 1.0) * 60.0), "   Pluie" if dn.raining else ""]
	if v != null:
		_info.text += "\n%d km/h   %s   %d tr/min\nMoteur %d %%   Carrosserie %d %%" % [
			absf(v.forward_speed()) * 3.6, "R" if v.gear < 0 else str(v.gear), v.rpm, v.engine_health, v.body_health]
	_crosshair.visible = player.aiming


## 12500 → « 12 500 »
static func _thousands(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = " " + s.right(3) + out
		s = s.left(s.length() - 3)
	return ("-" if n < 0 else "") + s + out


func _label(font_size: int, h: HorizontalAlignment, v: VerticalAlignment, offsets: Vector4) -> Label:
	var l := Label.new()
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.offset_left = offsets.x
	l.offset_top = offsets.y
	l.offset_right = offsets.z
	l.offset_bottom = offsets.w
	l.horizontal_alignment = h
	l.vertical_alignment = v
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override(&"font_size", font_size)
	l.add_theme_constant_override(&"outline_size", 6)
	l.add_theme_color_override(&"font_outline_color", Color.BLACK)
	add_child(l)
	return l
