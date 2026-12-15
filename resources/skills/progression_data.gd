class_name ProgressionData
extends Resource
## Опыт и уровни партии. Опыт общий: за моба, убитого любым игроком, его получают все.
## Уровень у всех один, навыки каждый выбирает себе сам. Числа предложены Claude (2026-12-14),
## правятся в resources/skills/progression.tres.

## Опыта до 2-го уровня.
@export var first_level_xp: int = 50
## Каждый следующий уровень дороже предыдущего во столько раз.
@export var xp_growth: float = 1.25
@export var max_level: int = 40
## Сколько навыков предлагают на выбор.
@export var choices: int = 3
@export var skills: Array[SkillData] = []


## Сколько всего опыта нужно, чтобы стоять на уровне level (1-й — с нуля).
func xp_for_level(level: int) -> int:
	var total := 0.0
	var step := float(first_level_xp)
	for i in range(1, level):
		total += step
		step *= xp_growth
	return roundi(total)


func level_for_xp(xp: int) -> int:
	var level := 1
	while level < max_level and xp >= xp_for_level(level + 1):
		level += 1
	return level


func find(skill_id: StringName) -> SkillData:
	for skill in skills:
		if skill.id == skill_id:
			return skill
	return null
