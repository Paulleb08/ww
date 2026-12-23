class_name Phone
extends PanelContainer
## Téléphone du héros (à pied) : croix haut pour l'ouvrir, haut/bas pour naviguer, A pour valider,
## B pour revenir ou raccrocher. Menus : Contacts (appel), Messages (SMS), Boulots (missions
## annexes), Sauvegarder. Clavier : flèches, Entrée, Retour arrière.

const MAIN: Array[String] = ["Contacts", "Messages", "Boulots", "Sauvegarder"]

var hud: Hud
var is_open: bool = false
var page: String = "main"
var index: int = 0

var _title: Label
var _list: Label
var _unread: int = 0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	custom_minimum_size = Vector2(320.0, 420.0)
	offset_left = -360.0
	offset_right = -40.0
	offset_top = -560.0
	offset_bottom = -140.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.07, 0.09, 0.94)
	style.border_color = Color(0.45, 0.47, 0.5)
	style.set_border_width_all(3)
	style.set_corner_radius_all(18)
	style.set_content_margin_all(18.0)
	add_theme_stylebox_override(&"panel", style)
	var box := VBoxContainer.new()
	add_child(box)
	_title = Label.new()
	_title.add_theme_font_size_override(&"font_size", 22)
	_title.add_theme_color_override(&"font_color", Color(1.0, 0.85, 0.4))
	box.add_child(_title)
	_list = Label.new()
	_list.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_list.custom_minimum_size.x = 284.0
	_list.add_theme_font_size_override(&"font_size", 20)
	box.add_child(_list)
	visible = false
	hud.missions.message.connect(_on_message)


func _process(_delta: float) -> void:
	var p := hud.player
	if not is_open:
		if Input.is_action_just_pressed(&"phone_up") and p.vehicle == null and not p.dead:
			open()
		return
	if p.vehicle != null or p.dead:
		close()
		return
	if Input.is_action_just_pressed(&"phone_up"):
		move(-1)
	elif Input.is_action_just_pressed(&"phone_down"):
		move(1)
	elif Input.is_action_just_pressed(&"phone_ok"):
		select()
	elif Input.is_action_just_pressed(&"phone_back"):
		back()


func open() -> void:
	is_open = true
	page = "main"
	index = 0
	hud.player.phone_open = true
	visible = true
	_refresh()


func close() -> void:
	is_open = false
	hud.player.phone_open = false
	visible = false


func move(step: int) -> void:
	index = posmod(index + step, maxi(_items().size(), 1))
	_refresh()


func back() -> void:
	if page == "main":
		close()
	else:
		page = "main"
		index = 0
		_refresh()


func select() -> void:
	var m := hud.missions
	match page:
		"main":
			page = ["contacts", "messages", "jobs", "save"][index]
			index = 0
			if page == "messages":
				_unread = 0
			elif page == "save":
				page = "main"
				hud.toast("Partie sauvegardée." if m.active.is_empty() and m.save_game() else "Impossible pendant une mission.", 2.5)
		"contacts":
			call_contact(index)
			close()
			return
		"jobs":
			if m.done.is_empty():
				hud.toast("Termine une première mission pour débloquer les boulots.", 3.0)
			elif not m.start_side_job(index):
				hud.toast("Disponible en ville, hors mission.", 2.5)
			close()
			return
	_refresh()


## Appel : le contact de la prochaine mission indique où le retrouver, les autres papotent.
func call_contact(i: int) -> void:
	var m := hud.missions
	var c: Dictionary = MissionData.CONTACTS[i]
	var who := String(c["name"]).get_slice(" ", 0)
	var line := String(c["idle"])
	var h := hud.player.hero
	var next := m.next_mission(h)
	if not next.is_empty() and int(next["contact"]) == i and m.active.is_empty():
		line = "On a besoin de vous. Rendez-vous ici : %s. Le point est sur le GPS." % hud.world.zone_name(m.next_start(h))
	hud.say(Heroes.LIST[h]["name"], "Allô ?", 1.2)
	hud.say(who, line, 2.0 + line.length() * 0.04)


func _items() -> Array[String]:
	var out: Array[String] = []
	match page:
		"main":
			out = MAIN.duplicate()
			if _unread > 0:
				out[1] = "Messages (%d)" % _unread
		"contacts":
			for c: Dictionary in MissionData.CONTACTS:
				out.append(String(c["name"]))
		"messages":
			var sms := hud.missions.sms
			for k: int in range(sms.size() - 1, maxi(sms.size() - 5, 0) - 1, -1):
				out.append(sms[k])
			if out.is_empty():
				out.append("Aucun message.")
		"jobs":
			for j: String in MissionData.SIDE_JOBS:
				out.append(j)
	return out


func _refresh() -> void:
	var dn := hud.world.day_night
	_title.text = "%02d:%02d   %s" % [int(dn.hour), int(fmod(dn.hour, 1.0) * 60.0), {"main": "Téléphone", "contacts": "Contacts",
		"messages": "Messages", "jobs": "Boulots (%d faits)" % hud.missions.jobs_done}[page]]
	var lines := PackedStringArray()
	var items := _items()
	for k: int in items.size():
		lines.append(("▶ " if k == index and page != "messages" else "   ") + items[k])
	_list.text = "\n".join(lines)


func _on_message(_text: String) -> void:
	_unread += 1
	hud.toast("Nouveau SMS (croix haut)", 3.0)
	GameInput.rumble(0.2, 0.0, 0.15)
	if is_open:
		_refresh()
