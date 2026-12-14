extends Node
## Шина сигналов для слабо связанных событий.

@warning_ignore("unused_signal")
signal player_spawned(peer_id: int)
@warning_ignore("unused_signal")
signal player_despawned(peer_id: int)
## Только у того, кто подошёл к торговцу: открыть окно торговли.
@warning_ignore("unused_signal")
signal merchant_opened(merchant: Node3D)
## Хост: игрок продал предмет (деньги уже в GameState).
@warning_ignore("unused_signal")
signal loot_sold(peer_id: int, item_id: StringName)
## Хост: игрок прошёл ворота замка внутрь (SortieGate).
@warning_ignore("unused_signal")
signal sortie_gate_entered(peer_id: int)
## У всех: флаг поднят, часть замка освобождена.
@warning_ignore("unused_signal")
signal part_liberated(part_id: StringName, part_name: String)
## Только у того, кто обыскивает: открыть окно обыска (источник — Corpse или сундук).
@warning_ignore("unused_signal")
signal loot_opened(source: Node3D)
## У всех: игрок перешёл между поверхностью и подземельем (ZoneArea.SURFACE / UNDERGROUND).
@warning_ignore("unused_signal")
signal player_zone_changed(peer_id: int, zone: StringName)
