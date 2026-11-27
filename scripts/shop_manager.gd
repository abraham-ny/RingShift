extends Node
## Ring color catalog, ownership, equipping and purchasing (coins only).
## All rings share one TorusMesh shape; only the material differs.
## Slots 0..3 are the four sorting categories (Team A..D).

const SLOT_NAMES: Array = ["Team A", "Team B", "Team C", "Team D"]

# id, display name, price, color, metallic, roughness
const CATALOG: Array = [
	{"id": "red", "name": "Ruby Red", "price": 0, "color": Color("e53935"), "metallic": 0.0, "rough": 0.3},
	{"id": "blue", "name": "Ocean Blue", "price": 0, "color": Color("1e88e5"), "metallic": 0.0, "rough": 0.3},
	{"id": "green", "name": "Emerald", "price": 0, "color": Color("2fbf4a"), "metallic": 0.0, "rough": 0.3},
	{"id": "yellow", "name": "Sunny Yellow", "price": 0, "color": Color("fdd835"), "metallic": 0.0, "rough": 0.3},
	{"id": "purple", "name": "Grape Purple", "price": 60, "color": Color("8e24aa"), "metallic": 0.0, "rough": 0.3},
	{"id": "orange", "name": "Tangerine", "price": 60, "color": Color("fb8c00"), "metallic": 0.0, "rough": 0.3},
	{"id": "pink", "name": "Bubblegum Pink", "price": 80, "color": Color("ff5fa2"), "metallic": 0.0, "rough": 0.3},
	{"id": "cyan", "name": "Electric Cyan", "price": 80, "color": Color("00e5ff"), "metallic": 0.0, "rough": 0.25},
	{"id": "white", "name": "Pearl White", "price": 100, "color": Color("f5f5f5"), "metallic": 0.0, "rough": 0.25},
	{"id": "lime", "name": "Acid Lime", "price": 90, "color": Color("aeea00"), "metallic": 0.0, "rough": 0.3},
	{"id": "teal", "name": "Lagoon Teal", "price": 90, "color": Color("009688"), "metallic": 0.0, "rough": 0.3},
	{"id": "magenta", "name": "Neon Magenta", "price": 110, "color": Color("d500f9"), "metallic": 0.0, "rough": 0.25},
	{"id": "silver", "name": "Chrome Silver", "price": 200, "color": Color("cfd8dc"), "metallic": 0.85, "rough": 0.2},
	{"id": "obsidian", "name": "Obsidian", "price": 220, "color": Color("2b3a42"), "metallic": 0.4, "rough": 0.15},
	{"id": "gold", "name": "Royal Gold", "price": 300, "color": Color("ffc400"), "metallic": 0.9, "rough": 0.22},
	{"id": "rosegold", "name": "Rose Gold", "price": 350, "color": Color("e8a598"), "metallic": 0.85, "rough": 0.25},
]

var _material_cache: Dictionary = {}


static func color_ids() -> Array:
	var ids: Array = []
	for item in CATALOG:
		var d: Dictionary = item
		ids.append(d["id"])
	return ids


func catalog() -> Array:
	return CATALOG


func item(id: String) -> Dictionary:
	for entry in CATALOG:
		var d: Dictionary = entry
		if d["id"] == id:
			return d
	return CATALOG[0]


func color_of(id: String) -> Color:
	var d: Dictionary = item(id)
	return d["color"]


func price_of(id: String) -> int:
	var d: Dictionary = item(id)
	return int(d["price"])


func name_of(id: String) -> String:
	var d: Dictionary = item(id)
	return str(d["name"])


## Shared glossy plastic material for a color id (cached).
func ring_material(id: String) -> StandardMaterial3D:
	if _material_cache.has(id):
		return _material_cache[id]
	var d: Dictionary = item(id)
	var m: StandardMaterial3D = StandardMaterial3D.new()
	var c: Color = d["color"]
	m.albedo_color = c
	m.metallic = float(d["metallic"])
	m.roughness = float(d["rough"])
	m.metallic_specular = 0.7
	m.rim_enabled = true
	m.rim = 0.25
	m.rim_tint = 0.4
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 0.08
	_material_cache[id] = m
	return m


func owned(id: String) -> bool:
	return SaveManager.owns_color(id)


func equipped_in_slot(slot: int) -> String:
	return SaveManager.equipped(slot)


func slot_of(id: String) -> int:
	for s in range(4):
		if SaveManager.equipped(s) == id:
			return s
	return -1


func equipped_color(slot: int) -> Color:
	return color_of(SaveManager.equipped(slot))


## Returns {"ok": bool, "reason": String}
func buy(id: String) -> Dictionary:
	if owned(id):
		return {"ok": false, "reason": "Already owned"}
	var price: int = price_of(id)
	if SaveManager.coins() < price:
		return {"ok": false, "reason": "Not enough coins"}
	if not SaveManager.spend_coins(price):
		return {"ok": false, "reason": "Not enough coins"}
	SaveManager.add_owned_color(id)
	AudioManager.play("buy")
	return {"ok": true, "reason": ""}


## Equips a color into a slot. If another slot already uses it, the two
## slots swap so sorting categories always stay visually distinct.
func equip(slot: int, id: String) -> bool:
	if not owned(id):
		return false
	var slots: Array = []
	for s in range(4):
		slots.append(SaveManager.equipped(s))
	var other: int = slots.find(id)
	if other == slot:
		return true
	if other != -1:
		slots[other] = slots[slot]
	slots[slot] = id
	SaveManager.set_equipped_slots(slots)
	return true


## Ring colors for gameplay: the first n equipped slots, as color ids.
func gameplay_color_ids(n: int) -> Array:
	var ids: Array = []
	for s in range(clampi(n, 1, 4)):
		ids.append(SaveManager.equipped(s))
	return ids
