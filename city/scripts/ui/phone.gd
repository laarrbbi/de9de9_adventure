# Nemla's phone, with the De9De9 app: jobs to take, the train, homes and
# cars. `at_station` says whether Nemla stands at a station (to travel).
class_name Phone
extends Control

signal closed

const TABS := ["jobs", "travel", "homes", "cars"]

var tab := "jobs"
var at_station := false
var nemla_at := Vector3.ZERO
var _list: VBoxContainer
var _intro: Label
var _tabs := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.08, 0.1, 0.55)
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(dim)
	var panel := UI.card(UI.PAGE, 22, Vector4(14, 10, 14, 12), true)
	panel.set_anchors_and_offsets_preset(PRESET_CENTER)
	panel.custom_minimum_size = Vector2(560, 340)
	panel.size = panel.custom_minimum_size
	panel.position = -panel.size / 2
	add_child(panel)
	var col := UI.vbox(8)
	panel.add_child(col)
	var top := UI.hbox(8)
	top.add_child(UI.picture("res://assets/textures/logo.png", Vector2(42, 36)))
	for t in TABS:
		var b := UI.button(W.t("phone." + t), UI.CARD, UI.INK, 14, Vector4(12, 0, 12, 0), 12, 36)
		UI.on_tap(b, func():
			Sfx.tap()
			open(t))
		top.add_child(b)
		_tabs[t] = b
	top.add_child(UI.spacer())
	var close := UI.button("×", UI.INK, Color.WHITE, 20, Vector4(12, 0, 12, 0), 18, 36)
	UI.on_tap(close, func():
		Sfx.tap()
		closed.emit())
	top.add_child(close)
	col.add_child(top)
	_intro = UI.wrapped(UI.label("", 12, UI.MUTED, "body700"))
	col.add_child(_intro)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = 236
	col.add_child(scroll)
	_list = UI.vbox(8)
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(_list)
	Game.changed.connect(redraw)


func open(name: String) -> void:
	tab = name
	redraw()


func redraw() -> void:
	if not is_inside_tree():
		return
	for t in _tabs:
		UI.restyle(_tabs[t], UI.TEAL if t == tab else UI.CARD)
		_tabs[t].get_child(0).add_theme_color_override("font_color", Color.WHITE if t == tab else UI.INK)
	UI.clear(_list)
	var s := Game.state
	match tab:
		"jobs":
			_intro.text = W.t("phone.jobsIntro")
			if not s.mission.is_empty():
				_list.add_child(_row(W.t("phone.current"), W.t("phone.job", {"kind": W.t("kind." + s.mission.kind), "client": s.mission.client}),
					W.t("phone.route", {"from": Game.place_name(s.mission.from), "to": Game.place_name(s.mission.to), "m": W.num(s.mission.dist)}),
					_button(W.t("phone.cancel"), UI.FAINT, func(): Game.cancel()), "res://assets/services/%s.png" % CityEconomy.JOBS[s.mission.kind].service))
			else:
				for i in Game.offers.size():
					var o: Dictionary = Game.offers[i]
					var pay := UI.price("+" + W.num(o.pay), 15, UI.INK, 16)
					var row := UI.hbox(6)
					row.add_child(pay)
					_list.add_child(_row(W.t("kind." + o.kind), W.t("phone.job", {"kind": W.t("kind." + o.kind), "client": o.client}),
						W.t("phone.route", {"from": Game.place_name(o.from), "to": Game.place_name(o.to), "m": W.num(o.dist)}),
						_button(W.t("phone.accept"), UI.GOLD, func():
							Game.accept(i, nemla_at)
							closed.emit(), row), "res://assets/services/%s.png" % CityEconomy.JOBS[o.kind].service))
				_list.add_child(_button(W.t("phone.newJobs"), UI.CARD, func():
					Sfx.tap()
					Game.refresh_offers()))
		"travel":
			_intro.text = W.t("phone.travelIntro")
			for city in CityEconomy.CITIES:
				var cost := CityShop.travel_cost(s, city)
				var action: Control
				if s.city == city:
					action = _chip(W.t("phone.here"))
				elif not at_station:
					action = _chip(W.t("phone.atStation"))
				else:
					action = _button(W.t("phone.free") if cost == 0 else W.t("phone.train"), UI.TEAL, func():
						closed.emit()
						Game.travel(city), null if cost == 0 else UI.price(W.num(cost), 14, Color.WHITE, 14))
				_list.add_child(_row("", W.t("city." + city), "", action, ""))
		"homes":
			_intro.text = W.t("phone.homesIntro")
			for h in CityEconomy.HOUSES:
				var action: Control = _chip("✓ " + W.t("phone.owned")) if s.houses.has(h.id) else (_chip(W.t("phone.goThere")) if s.city == h.city else _chip(W.t("phone.inCity", {"city": W.t("city." + h.city)})))
				_list.add_child(_row(W.t("city." + h.city), W.t("home." + h.id), "", action, "", UI.price(W.num(h.price), 14, UI.GOLD_INK, 14) if not s.houses.has(h.id) else null))
		"cars":
			_intro.text = W.t("phone.carsIntro")
			for c in CityEconomy.CARS:
				var action: Control
				if s.car == c.id:
					action = _chip(W.t("phone.driving"))
				elif s.cars.has(c.id):
					action = _button(W.t("phone.drive"), UI.TEAL, func(): Game.buy_car(c.id))
				else:
					action = _button("", UI.GOLD, func(): Game.buy_car(c.id), UI.price(W.num(c.price), 14, UI.INK, 15))
				_list.add_child(_row(W.t("phone.speed", {"n": roundi(c.speed * 3.6)}), W.t("car." + c.id), "", action, ""))


func _row(small: String, title: String, sub: String, action: Control, icon: String, extra: Control = null) -> Control:
	var card := UI.card(UI.CARD, 14, Vector4(10, 8, 10, 8), true)
	var row := UI.hbox(10)
	if icon != "":
		row.add_child(UI.centered(UI.picture(icon, Vector2(34, 34))))
	var text := UI.vbox(1)
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	if small != "":
		text.add_child(UI.caps(small))
	text.add_child(UI.label(title, 14, UI.INK, "body800"))
	if sub != "":
		text.add_child(UI.label(sub, 11, UI.MUTED, "body600"))
	row.add_child(text)
	if extra:
		row.add_child(UI.centered(extra))
	row.add_child(UI.centered(action))
	card.add_child(row)
	return card


func _button(text: String, fill: Color, action: Callable, content: Control = null) -> PanelContainer:
	var inner: Control
	if content and text != "":
		inner = UI.hbox(6)
		inner.add_child(UI.label(text, 14, UI.INK if fill != UI.TEAL else Color.WHITE, "display"))
		inner.add_child(content)
	elif content:
		inner = content
	else:
		inner = UI.label(text, 14, UI.INK if fill != UI.TEAL else Color.WHITE, "display")
	var b := UI.button(inner, fill, UI.INK, 14, Vector4(12, 0, 12, 0), 12, 38)
	UI.on_tap(b, action)
	return b


func _chip(text: String) -> PanelContainer:
	var c := UI.card(UI.FAINT, 999, Vector4(10, 5, 10, 5), false)
	c.add_child(UI.label(text, 12, UI.MUTED, "body800"))
	return c
