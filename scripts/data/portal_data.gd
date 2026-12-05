class_name PortalData
extends RefCounted
## Портал этапа 1: не работает, но его надо защищать и чинить.

const SIZE := Vector2i(4, 5)
## Портал стоит по центру площадки старта (на карте 1500 левая колонка 748).
const ORIGIN_X := 748
const MAX_HP := 500.0
## Одна починка: столько ресурсов за столько здоровья.
const REPAIR_COST := {&"stone": 10, &"iron_ingot": 2}
const REPAIR_AMOUNT := 100.0
## Ресурсы для починки берутся и из сундуков в этом радиусе от портала.
const CHEST_RADIUS := 6
