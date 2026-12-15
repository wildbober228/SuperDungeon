class_name LevelHud
extends Control
## Опыт партии (тонкая полоска сверху, уровень) и выбор навыка на новом уровне, как в
## Vampire Survivors: три карточки внизу, клавиши 1, 2, 3. Игра не встаёт (кооп), мышь
## остаётся в игре — выбрать можно на ходу или отложить: невыбранные навыки копятся.

## Короткое сообщение в HUD («Новый уровень»).
signal notice(text: String)

## Ответ хоста не пришёл за столько секунд — снова показываем выбор.
@export var answer_timeout: float = 2.0

var _player_name: String = ""
var _offer: Array[SkillData] = []
var _waiting: float = -1.0
var _level: int = 1

@onready var _xp_bar: ProgressBar = %XpBar
@onready var _level_label: Label = %LevelLabel
@onready var _picker: Control = %Picker
@onready var _header: Label = %PickerHeader
@onready var _cards: Array[SkillCard] = [%Card1, %Card2, %Card3]
@onready var _sound: AudioStreamPlayer = %LevelUpSound


func _ready() -> void:
	GameState.xp_changed.connect(_on_xp_changed)
	GameState.skills_changed.connect(_on_skills_changed)
	_picker.visible = false
	_level = GameState.get_level()
	_refresh_bar()


## HUD нашёл своего игрока.
func bind(player_name: String) -> void:
	_player_name = player_name
	_level = GameState.get_level()
	_offer.clear()
	_refresh_bar()
	_refresh_offer()


func _process(delta: float) -> void:
	if _waiting >= 0.0:
		_waiting += delta
		if _waiting > answer_timeout:
			_waiting = -1.0
			_refresh_offer()


func _unhandled_input(event: InputEvent) -> void:
	if not _picker.visible or _waiting >= 0.0:
		return
	for i in _offer.size():
		if event.is_action_pressed("skill_%d" % (i + 1)):
			_choose(i)
			get_viewport().set_input_as_handled()
			return


func _choose(index: int) -> void:
	var skill := _offer[index]
	_offer.clear()
	_picker.visible = false
	_waiting = 0.0
	notice.emit("Навык: %s" % skill.title)
	# У хоста ответ приходит сразу (call_local) и уже внутри этого вызова показывает новый выбор.
	GameState.request_skill.rpc_id(1, skill.id)


func _on_xp_changed(_xp: int, level: int) -> void:
	_refresh_bar()
	if level > _level and not _player_name.is_empty():
		_sound.play()
		notice.emit("Новый уровень: %d!" % level)
	_level = level
	_refresh_offer()


func _on_skills_changed() -> void:
	# Пришёл ответ на наш выбор (или выбрал кто-то другой — тогда предложение не трогаем).
	_waiting = -1.0
	_refresh_offer()


func _refresh_bar() -> void:
	_xp_bar.value = GameState.get_level_progress() if GameState.progression else 0.0
	_level_label.text = "Ур. %d" % GameState.get_level()


func _refresh_offer() -> void:
	var left := GameState.get_picks_left(_player_name) if not _player_name.is_empty() and GameState.progression else 0
	if left <= 0 or _waiting >= 0.0:
		if left <= 0:
			_offer.clear()
		_picker.visible = false
		return
	# Предложение могло устареть: навык добрал максимум.
	_offer.assign(_offer.filter(func(s: SkillData) -> bool: return GameState.get_rank(_player_name, s.id) < s.max_rank))
	if _offer.size() < mini(GameState.progression.choices, _cards.size()):
		_roll_offer()
	if _offer.is_empty():
		_picker.visible = false
		return
	_header.text = "Новый уровень — выбери навык: 1, 2 или 3" + ("   (ещё %d)" % (left - 1) if left > 1 else "")
	for i in _cards.size():
		_cards[i].visible = i < _offer.size()
		if i < _offer.size():
			_cards[i].show_skill(i + 1, _offer[i], GameState.get_rank(_player_name, _offer[i].id))
	_picker.visible = true


func _roll_offer() -> void:
	var pool: Array[SkillData] = []
	for skill in GameState.progression.skills:
		if GameState.get_rank(_player_name, skill.id) < skill.max_rank:
			pool.append(skill)
	pool.shuffle()
	_offer.assign(pool.slice(0, mini(GameState.progression.choices, _cards.size())))
