extends RefCounted
## Хост хранит одну кампанию. До загрузки уровня восстанавливаем карту и флаги,
## после появления каждого игрока — его вещи. Сетевые id между сессиями меняются.

const DIR := "user://saves"
const FILE := DIR + "/castle.save"
const BACKUP := FILE + ".bak"
const VERSION := 1

var active := false
var party := {}


static func exists() -> bool:
	return FileAccess.file_exists(FILE) or FileAccess.file_exists(BACKUP)


static func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() < 65 or file.get_length() > 4194304:
		return {}
	var digest := file.get_buffer(64).get_string_from_ascii()
	var bytes := file.get_buffer(file.get_length() - 64)
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(bytes)
	if digest != hash.finish().hex_encode():
		return {}
	var data = bytes_to_var(bytes)
	if not data is Dictionary or data.get("version") != VERSION:
		return {}
	if not data.get("game") is Dictionary or not data.get("party") is Dictionary or not data.get("map") is Dictionary:
		return {}
	for key in ["revealed", "revealed_under"]:
		if Marshalls.base64_to_raw(data.map.get(key, "")).size() != MapState.columns() * MapState.rows():
			return {}
	return data


static func read_campaign() -> Dictionary:
	var data := _read(FILE)
	return _read(BACKUP) if data.is_empty() else data


func start(data: Dictionary) -> void:
	active = true
	party = data.get("party", {}).duplicate(true)
	if not data.is_empty():
		GameState.from_dict(data.game)
		MapState.from_dict(data.map)


func remember(player: Player) -> void:
	if not active:
		return
	var equipment := player.get_loadout()
	var levels := PackedInt32Array()
	for slot in equipment.gear.size():
		levels.append(equipment.get_gear(slot).level)
	var bag := player.get_inventory()
	party[player.player_name] = {"levels": levels, "oil": equipment.oil,
		"slots": bag.slots.duplicate(), "held": bag.held}


func restore(player: Player) -> void:
	if not active or not party.has(player.player_name):
		return
	var info: Dictionary = party[player.player_name]
	var loadout := player.get_loadout()
	for base in loadout.starter.to_list():
		var item: GearData = base
		while item.next and item.level < info.levels[base.slot]:
			item = item.next
		if item != base:
			loadout.equip(item)
	loadout._set_oil(clampf(info.oil, 0.0, loadout.get_lantern().capacity))
	var bag := player.get_inventory()
	var slots: PackedStringArray = info.slots.duplicate()
	slots.resize(bag.capacity)
	bag.slots = slots
	bag.held = info.held


func save(players: Node) -> Error:
	if not active:
		return OK
	for player: Player in players.get_children():
		if not player.is_queued_for_deletion():
			remember(player)
	var err := DirAccess.make_dir_recursive_absolute(DIR)
	if err != OK:
		return err
	var bytes := var_to_bytes({"version": VERSION, "party": party,
		"game": GameState.to_dict(), "map": MapState.to_dict()})
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(bytes)
	var tmp := FILE + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if not file:
		return FileAccess.get_open_error()
	file.store_string(hash.finish().hex_encode())
	file.store_buffer(bytes)
	file.close()
	if _read(tmp).is_empty():
		return ERR_FILE_CORRUPT
	# Не заменяем исправную резервную копию повреждённым основным файлом.
	if not _read(FILE).is_empty():
		err = DirAccess.rename_absolute(FILE, BACKUP)
		if err != OK:
			return err
	return DirAccess.rename_absolute(tmp, FILE)
