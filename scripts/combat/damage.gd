class_name Damage
extends RefCounted
## Формулы урона.


static func reduce(amount: float, defense: float) -> float:
	if defense <= 0.0:
		return amount
	return amount * (1.0 - defense / (defense + CombatData.ARMOR_K))
