extends Control
## Shop: browse ring colors, preview a 3D ring in that color, buy with coins
## (with confirmation) and equip colors independently for the four sorting
## categories (Team A-D). Purchases and equips persist via SaveManager.

const UIKit = preload("res://scripts/ui_kit.gd")

var _coins_label: Label
var _grid: GridContainer
var _selected: String = "red"
var _slot: int = 0
var _preview_ring: MeshInstance3D
var _preview_name: Label
var _preview_state: Label
var _action_box: VBoxContainer
var _slot_row: HBoxContainer
var _confirm: Control = null
var _msg: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(MenuBackground.new())
	var m: MarginContainer = MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		m.add_theme_constant_override("margin_" + side, 50)
	m.add_theme_constant_override("margin_top", 24)
	m.add_theme_constant_override("margin_bottom", 24)
	add_child(m)
	var root: VBoxContainer = VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	m.add_child(root)
	var head: HBoxContainer = HBoxContainer.new()
	root.add_child(head)
	var title: Label = UIKit.label("SHOP", 64, UIKit.YELLOW)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_coins_label = UIKit.label("", 36, UIKit.YELLOW, HORIZONTAL_ALIGNMENT_RIGHT)
	_coins_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(_coins_label)
	var body: HBoxContainer = HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 20)
	root.add_child(body)
	# Color grid (scrollable)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(_grid)
	# Preview panel
	var pp: PanelContainer = PanelContainer.new()
	pp.custom_minimum_size = Vector2(440, 0)
	body.add_child(pp)
	var pv: VBoxContainer = VBoxContainer.new()
	pv.add_theme_constant_override("separation", 8)
	pp.add_child(pv)
	pv.add_child(_build_preview_viewport())
	_preview_name = UIKit.label("", 32, UIKit.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	pv.add_child(_preview_name)
	_preview_state = UIKit.label("", 20, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	pv.add_child(_preview_state)
	_action_box = VBoxContainer.new()
	pv.add_child(_action_box)
	pv.add_child(UIKit.label("Equip into sorting team:", 18, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	_slot_row = UIKit.choice_row([0, 1, 2, 3], _slot, _on_slot, Shop.SLOT_NAMES)
	pv.add_child(_slot_row)
	_msg = UIKit.label("", 20, UIKit.GOOD, HORIZONTAL_ALIGNMENT_CENTER)
	pv.add_child(_msg)
	root.add_child(UIKit.button("Back", func(): App.goto(App.SCENE_MENU), Vector2(0, 54)))
	SaveManager.coins_changed.connect(func(_t): _refresh())
	_selected = Shop.equipped_in_slot(0)
	_refresh()


func _build_preview_viewport() -> Control:
	var svc: SubViewportContainer = SubViewportContainer.new()
	svc.custom_minimum_size = Vector2(400, 250)
	svc.stretch = true
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(400, 250)
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	svc.add_child(vp)
	var cam: Camera3D = Camera3D.new()
	cam.position = Vector3(0.0, 0.9, 2.5)
	cam.rotation_degrees = Vector3(-18.0, 0.0, 0.0)
	cam.fov = 40.0
	vp.add_child(cam)
	var light: DirectionalLight3D = DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-40.0, 30.0, 0.0)
	light.light_energy = 1.3
	vp.add_child(light)
	var env: WorldEnvironment = WorldEnvironment.new()
	var e: Environment = Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("b5d3ff")
	e.ambient_light_energy = 0.7
	env.environment = e
	vp.add_child(env)
	_preview_ring = MeshInstance3D.new()
	var tm: TorusMesh = TorusMesh.new()
	tm.inner_radius = 0.42
	tm.outer_radius = 0.64
	tm.rings = 40
	tm.ring_segments = 16
	_preview_ring.mesh = tm
	_preview_ring.rotation_degrees = Vector3(35.0, 0.0, 15.0)
	_preview_ring.position = Vector3(0.0, 0.55, 0.0)
	vp.add_child(_preview_ring)
	return svc


func _process(delta: float) -> void:
	if _preview_ring != null:
		_preview_ring.rotate_y(delta * 0.9)
		_preview_ring.rotation.x = deg_to_rad(35.0) + sin(Time.get_ticks_msec() / 900.0) * 0.25


func _on_slot(v: Variant) -> void:
	_slot = int(v)
	_refresh()


func _refresh() -> void:
	_coins_label.text = "%d coins" % SaveManager.coins()
	for c in _grid.get_children():
		c.queue_free()
	for entry in Shop.catalog():
		var d: Dictionary = entry
		var id: String = str(d["id"])
		var b: Button = Button.new()
		b.custom_minimum_size = Vector2(170, 104)
		b.focus_mode = Control.FOCUS_NONE
		var is_sel: bool = (id == _selected)
		var col: Color = d["color"]
		var border: Color = UIKit.YELLOW if is_sel else col.lightened(0.3)
		var bw: int = 4 if is_sel else 2
		b.add_theme_stylebox_override("normal", UIKit.box(col.darkened(0.35), 44, border, bw))
		b.add_theme_stylebox_override("hover", UIKit.box(col.darkened(0.15), 44, Color.WHITE, 3))
		b.add_theme_stylebox_override("pressed", UIKit.box(col, 44, Color.WHITE, 3))
		var st: String = ""
		if Shop.owned(id):
			var s: int = Shop.slot_of(id)
			st = "Equipped: %s" % Shop.SLOT_NAMES[s] if s >= 0 else "Owned"
		else:
			st = "%d coins" % int(d["price"])
		b.text = "%s\n%s" % [d["name"], st]
		b.add_theme_font_size_override("font_size", 17)
		b.pressed.connect(_select.bind(id))
		b.mouse_entered.connect(func(): AudioManager.hover())
		_grid.add_child(b)
	_update_preview()


func _select(id: String) -> void:
	AudioManager.click()
	_selected = id
	_msg.text = ""
	_refresh()


func _update_preview() -> void:
	var d: Dictionary = Shop.item(_selected)
	_preview_ring.material_override = Shop.ring_material(_selected)
	_preview_name.text = str(d["name"])
	for c in _action_box.get_children():
		c.queue_free()
	if Shop.owned(_selected):
		var cur: String = Shop.equipped_in_slot(_slot)
		if cur == _selected:
			_preview_state.text = "Equipped as %s" % Shop.SLOT_NAMES[_slot]
		else:
			_preview_state.text = "Owned"
			_action_box.add_child(UIKit.accent_button("Equip as %s" % Shop.SLOT_NAMES[_slot], _equip, UIKit.TEAL.darkened(0.2)))
	else:
		var price: int = int(d["price"])
		_preview_state.text = "Price: %d coins" % price
		var buy: Button = UIKit.accent_button("Buy for %d coins" % price, _ask_buy, UIKit.CORAL)
		buy.disabled = SaveManager.coins() < price
		_action_box.add_child(buy)
		if SaveManager.coins() < price:
			_action_box.add_child(UIKit.label("Need %d more coins" % (price - SaveManager.coins()), 18, UIKit.BAD, HORIZONTAL_ALIGNMENT_CENTER))


func _equip() -> void:
	if Shop.equip(_slot, _selected):
		AudioManager.play("place", 0.7)
		_msg.text = "%s is now your %s color" % [Shop.name_of(_selected), Shop.SLOT_NAMES[_slot]]
		_refresh()


func _ask_buy() -> void:
	if _confirm != null and is_instance_valid(_confirm):
		return
	var price: int = Shop.price_of(_selected)
	var m: Dictionary = UIKit.make_modal(self, "CONFIRM PURCHASE", 520.0)
	_confirm = m["overlay"]
	var box: VBoxContainer = m["box"]
	var l: Label = UIKit.label("Buy %s for %d coins?\nYou will have %d coins left." % [Shop.name_of(_selected), price, SaveManager.coins() - price], 22, UIKit.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	box.add_child(l)
	box.add_child(UIKit.accent_button("Buy", _do_buy, UIKit.GOOD.darkened(0.3)))
	box.add_child(UIKit.button("Cancel", _close_confirm))


func _close_confirm() -> void:
	if _confirm != null and is_instance_valid(_confirm):
		_confirm.queue_free()
	_confirm = null


func _do_buy() -> void:
	var res: Dictionary = Shop.buy(_selected)
	_close_confirm()
	if bool(res["ok"]):
		_msg.add_theme_color_override("font_color", UIKit.GOOD)
		_msg.text = "Purchased %s!" % Shop.name_of(_selected)
		SaveManager.save()
	else:
		_msg.add_theme_color_override("font_color", UIKit.BAD)
		_msg.text = str(res["reason"])
	_refresh()
