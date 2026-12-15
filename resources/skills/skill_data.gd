class_name SkillData
extends Resource
## Навык за уровень, как в Vampire Survivors: на новом уровне каждому игроку предлагают три
## случайных навыка, он берёт один. Ранги складываются до max_rank. Числа предложены Claude
## (2026-12-14), правятся в resources/skills/*.tres.

## Что меняет навык. Новые — только в конец: id в сохранениях не трогаем, а stat — число.
enum Stat { MAX_HP, DAMAGE, ATTACK_SPEED, MAX_STAMINA, STAMINA_REGEN, MOVE_SPEED, LIFESTEAL, BLOCK_COST,
	CLINCH, OIL_SAVING, QUIET, HP_REGEN }

@export var id: StringName
@export var title: String = ""
## Описание одного ранга; {v} — прибавка за ранг.
@export var description: String = ""
@export var stat: Stat = Stat.MAX_HP
## Прибавка за ранг: доля для процентов (0.08 = 8%), иначе в единицах (HP, выносливость).
@export var per_rank: float = 0.1
@export var percent: bool = true
@export var max_rank: int = 5


func describe() -> String:
	var value := "%d%%" % roundi(per_rank * 100.0) if percent else "%s" % String.num(per_rank, 1).trim_suffix(".0")
	return description.replace("{v}", value)
