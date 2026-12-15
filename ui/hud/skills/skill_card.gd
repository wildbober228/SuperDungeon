class_name SkillCard
extends PanelContainer
## Карточка навыка на выбор: клавиша, название, ранги, что даёт.

@onready var _key: Label = %Key
@onready var _title: Label = %Title
@onready var _ranks: Label = %Ranks
@onready var _description: Label = %Description


func show_skill(key: int, skill: SkillData, rank: int) -> void:
	_key.text = "[%d]" % key
	_title.text = skill.title
	_ranks.text = "Новый навык · рангов %d" % skill.max_rank if rank == 0 \
		else "Ранг %d → %d из %d" % [rank, rank + 1, skill.max_rank]
	_description.text = skill.describe()
