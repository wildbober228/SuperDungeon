class_name EntryRow
extends HBoxContainer
## Строка списка: иконка, название, пояснение, цена (если есть) и кнопка действия.
## Покупка у торговца и окно обыска. key возвращается в action_pressed.

signal action_pressed(key: Variant)

var key: Variant


## price < 0 — без цены.
func setup(row_key: Variant, icon: Texture2D, title: String, subtitle: String, price: int, action_text: String) -> void:
	key = row_key
	(%Icon as TextureRect).texture = icon
	(%Title as Label).text = title
	(%Subtitle as Label).text = subtitle
	(%Subtitle as Label).visible = not subtitle.is_empty()
	(%Price as Label).text = str(price)
	(%Price as Label).visible = price >= 0
	(%Coin as TextureRect).visible = price >= 0
	(%Action as Button).text = action_text


func set_enabled(enabled: bool) -> void:
	(%Action as Button).disabled = not enabled


func _on_action_pressed() -> void:
	action_pressed.emit(key)
