class_name HorrorData
extends Resource
## Числа хоррор-моба: его ИИ (Horror) и режиссёр охоты (HorrorDirector).
## Все значения предложены Claude (2026-12-14), правятся в resources/enemies/horror.tres.

@export_group("Тревога")
## Тревога растёт от 0 до 1; на 1 начинается охота. Столько в секунду даёт каждый игрок под землёй.
@export var alarm_per_second: float = 0.004
## Добавка в секунду, пока игрок бежит.
@export var alarm_sprint: float = 0.012
## Добавка в секунду речи обычной громкости (voice_reference_loudness); громче — больше, до ×2.
@export var alarm_voice: float = 0.03
@export var voice_reference_loudness: float = 0.08
## Добавка за каждый удар мечом.
@export var alarm_swing: float = 0.015
## Тревога спадает в секунду, пока под землёй никого.
@export var alarm_decay: float = 0.01
## Память о том, кто шумел (по ней выбирается жертва), гаснет в секунду.
@export var noise_decay: float = 0.02

@export_group("Охота")
## Охота длится не дольше этого, с: потом моб уходит сам.
@export var hunt_time: float = 110.0
## Покой после охоты без хвата, с. Тревога в покое не растёт.
@export var calm_after_hunt: float = 60.0
## Покой после хвата (убил или отогнали), с.
@export var calm_after_grab: float = 150.0
## От начала охоты до первого выхода из норы, с: в это время в стене слышен скрежет.
@export var first_emerge_delay: float = 5.0
## Пауза между уходом в нору и выходом из другой, с.
@export var reemerge_delay := Vector2(8.0, 16.0)
## Скрежет в стене начинается за столько секунд до выхода.
@export var scrape_lead: float = 4.0
## Нора для выхода — на таком расстоянии от жертвы, м.
@export var hole_range := Vector2(7.0, 24.0)

@export_group("Движение")
## Крадётся: быстрее шага игрока (3.2), медленнее бега (5.2).
@export var stalk_speed: float = 3.6
## Пятится от взгляда.
@export var retreat_speed: float = 2.6
## Бросок: быстрее бега игрока.
@export var charge_speed: float = 6.6
## Бежит в нору, когда отогнали.
@export var flee_speed: float = 7.0
## Тащит тело к норе.
@export var drag_speed: float = 1.8
@export var turn_speed: float = 7.0
## Вылезает из норы и залезает в неё столько секунд.
@export var emerge_time: float = 1.6
@export var enter_time: float = 1.2

@export_group("Взгляд")
## Игрок «смотрит» на моба, если тот ближе этого угла к центру экрана, градусы.
@export var view_half_angle: float = 40.0
## Без света взгляд останавливает моба только с такого расстояния, м (со светом — дальность фонаря).
@export var dark_sight_range: float = 2.5
## Под взглядом стоит столько секунд, потом пятится к норе.
@export var freeze_time: float = 0.7
## Отвернулись на столько секунд — снова крадётся (из замирания).
@export var freeze_release: float = 0.4
## Отвернулись на столько секунд, пока он пятится, — возвращается.
@export var retreat_resume: float = 3.0
## Столько секунд взгляда в сумме — и он бросается. Злость гаснет, пока на него не смотрят.
@export var stare_limit: float = 3.0
@export var anger_decay: float = 0.35

@export_group("Хват")
## Хватает с такого расстояния, м.
@export var grab_range: float = 1.3
## Урон жертве в секунду, пока держит.
@export var grab_dps: float = 10.0
## Урон приходит порциями раз в столько секунд.
@export var grab_tick: float = 0.5
## Крик перед броском, с: время среагировать.
@export var charge_windup: float = 0.9
## Бросок длится не дольше этого, с.
@export var charge_time: float = 8.0

@export_group("Голоса")
## Пауза между чужими голосами из темноты, с.
@export var mimic_interval := Vector2(18.0, 40.0)
## Голоса начинаются с такой тревоги.
@export var mimic_min_alarm: float = 0.45
## Запоминаем фразы такой длины, с.
@export var phrase_length := Vector2(0.6, 4.0)
## Тишина дольше этого — фраза кончилась, с.
@export var phrase_gap: float = 0.35
## Сколько последних фраз каждого игрока помним.
@export var phrases_per_player: int = 6
## Голос звучит из норы на таком расстоянии от жертвы, м.
@export var mimic_range := Vector2(5.0, 20.0)

@export_group("Предупреждения")
## Фонарь начинает мерцать, когда моб ближе этого, м.
@export var lantern_flicker_range: float = 11.0
