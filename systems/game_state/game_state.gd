extends Node
## Состояние партии: общий кошелёк, номер вылазки, освобождённые части замка, общий опыт
## и навыки игроков. Меняет только хост, клиенты получают через Sync (game_state_sync.tres).
## Всё постоянное для сохранения — здесь (to_dict / from_dict).

signal money_changed(money: int)
signal sortie_changed(sortie: int)
signal liberated_changed
## Опыт партии изменился; level — уровень после изменения.
signal xp_changed(xp: int, level: int)
## У кого-то из игроков изменились навыки.
signal skills_changed

## Опыт, уровни и список навыков.
@export var progression: ProgressionData

## Только хост. Стабильный путь точки и номер врага внутри неё.
var defeated: Dictionary = {}

var money: int = 0:
	set(value):
		money = value
		money_changed.emit(money)
var sortie: int = 0:
	set(value):
		sortie = value
		sortie_changed.emit(sortie)
var liberated_parts: PackedStringArray = []:
	set(value):
		liberated_parts = value
		liberated_changed.emit()
var xp: int = 0:
	set(value):
		xp = value
		xp_changed.emit(xp, get_level())
## Имя игрока → {id навыка: ранг}. По имени, а не по peer_id: id меняются между сессиями.
var skill_ranks: Dictionary = {}:
	set(value):
		skill_ranks = value
		skills_changed.emit()


## Хост: новая игра.
func reset() -> void:
	defeated.clear()
	money = 0
	sortie = 0
	liberated_parts = PackedStringArray()
	xp = 0
	skill_ranks = {}


## Хост: часть замка освобождена (флаг поднят). Синхронизатор раздаёт новый список.
func liberate(part_id: StringName) -> void:
	if not multiplayer.is_server() or liberated_parts.has(String(part_id)):
		return
	var parts := liberated_parts.duplicate()
	parts.append(String(part_id))
	liberated_parts = parts


## Хост: деньги в общий кошелёк.
func add_money(amount: int) -> void:
	if multiplayer.is_server():
		money += amount


## Хост: потратить из общего кошелька; false — не хватает.
func spend_money(amount: int) -> bool:
	if not multiplayer.is_server() or money < amount:
		return false
	money -= amount
	return true


# --- Опыт и навыки ---

## Хост: опыт всей партии (за убитого моба).
func add_xp(amount: int) -> void:
	if multiplayer.is_server() and amount > 0:
		xp += amount


func get_level() -> int:
	return progression.level_for_xp(xp) if progression else 1


## Доля пути до следующего уровня (0…1).
func get_level_progress() -> float:
	var level := get_level()
	var from := progression.xp_for_level(level)
	var to := progression.xp_for_level(level + 1)
	return clampf(float(xp - from) / float(maxi(to - from, 1)), 0.0, 1.0)


func get_rank(player_name: String, skill_id: StringName) -> int:
	return int((skill_ranks.get(player_name, {}) as Dictionary).get(String(skill_id), 0))


## Сколько навыков игрок ещё может взять: по одному за каждый уровень после первого.
func get_picks_left(player_name: String) -> int:
	var spent := 0
	for rank: int in (skill_ranks.get(player_name, {}) as Dictionary).values():
		spent += rank
	return maxi(get_level() - 1 - spent, 0)


## Суммарная прибавка игрока от навыков этого вида (доля или единицы, как в SkillData.per_rank).
func get_bonus(player_name: String, stat: SkillData.Stat) -> float:
	var total := 0.0
	if progression == null:
		return total
	var ranks: Dictionary = skill_ranks.get(player_name, {})
	for skill in progression.skills:
		if skill.stat == stat:
			total += skill.per_rank * int(ranks.get(String(skill.id), 0))
	return total


## Владелец → хост: игрок берёт навык. Хост проверяет, есть ли свободный выбор.
@rpc("any_peer", "call_local", "reliable")
func request_skill(skill_id: StringName) -> void:
	if not multiplayer.is_server():
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender == 0:
		sender = 1
	var player_name: String = Net.players.get(sender, "")
	var skill := progression.find(skill_id) if progression else null
	if player_name == "" or skill == null or get_picks_left(player_name) <= 0:
		return
	if get_rank(player_name, skill_id) >= skill.max_rank:
		return
	var all := skill_ranks.duplicate(true)
	var ranks: Dictionary = all.get(player_name, {})
	ranks[String(skill_id)] = int(ranks.get(String(skill_id), 0)) + 1
	all[player_name] = ranks
	skill_ranks = all


func to_dict() -> Dictionary:
	return {"defeated": defeated.duplicate(), "money": money, "sortie": sortie, "liberated_parts": Array(liberated_parts), "xp": xp,
		"skill_ranks": skill_ranks.duplicate(true)}


func from_dict(data: Dictionary) -> void:
	defeated = data.get("defeated", {}).duplicate()
	money = int(data.get("money", 0))
	sortie = int(data.get("sortie", 0))
	liberated_parts = PackedStringArray(data.get("liberated_parts", []))
	xp = int(data.get("xp", 0))
	skill_ranks = (data.get("skill_ranks", {}) as Dictionary).duplicate(true)
