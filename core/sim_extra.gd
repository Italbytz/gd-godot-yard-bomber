class_name SimExtra
extends RefCounted

enum Type {
	NONE = -1,
	POWER,
	BOMB,
	SKATEBOARD,
	KICK,
	GLOVE,
	OVERDRIVE,
	REVERSE,
	AUTOBOMB,
	PIERCE_BOMB,
	LINE_BOMB,
	FULL_FIRE,
	SHIELD,
	SLOW,
	NO_BOMB,
	SHORT_FUSE,
	WEAK_FLAME,
	REMOTE_CONTROL,
	BLACKOUT,
}

const ALL_TYPES := 18
const CLASSIC_EXTRAS: Array[int] = [Type.POWER, Type.BOMB, Type.SKATEBOARD, Type.KICK, Type.GLOVE]
const CLASSIC_DISEASES: Array[int] = [Type.OVERDRIVE, Type.REVERSE, Type.AUTOBOMB]
const ALL_DISEASES: Array[int] = [
	Type.OVERDRIVE, Type.REVERSE, Type.AUTOBOMB,
	Type.SLOW, Type.NO_BOMB, Type.SHORT_FUSE, Type.WEAK_FLAME,
	Type.BLACKOUT,
]
const SPECIAL_WEIGHTS := {
	Type.KICK: 4,
	Type.GLOVE: 4,
	Type.PIERCE_BOMB: 2,
	Type.LINE_BOMB: 2,
	Type.FULL_FIRE: 1,
	Type.SHIELD: 1,
	Type.REMOTE_CONTROL: 1,
}


# Würfelt den Drop einer zerstörten Box im Bucket-System:
# Basis-Power-Ups (Power/Bomb/Skateboard) behalten konstante 12,5 % je Kategorie.
# Neue Spezial-Power-Ups und Diseases teilen sich ausschließlich Bucket 3 bzw. Bucket 4.
static func roll(rng: RandomNumberGenerator, disabled: Array = []) -> int:
	if _all_disabled(disabled):
		return Type.NONE
	for _attempt in range(64):
		var result := _roll_once(rng, disabled)
		if result == Type.NONE or result not in disabled:
			return result
	return Type.NONE


static func _all_disabled(disabled: Array) -> bool:
	for t in range(ALL_TYPES):
		if t not in disabled:
			return false
	return true


static func _roll_once(rng: RandomNumberGenerator, disabled: Array) -> int:
	match rng.randi() % 8:
		0:
			return Type.POWER
		1:
			return Type.BOMB
		2:
			return Type.SKATEBOARD
		3:
			var picked := _pick_weighted_special(rng, disabled)
			# Sentinel: wenn der ganze Bucket deaktiviert ist, erzwingt ein nicht-NONE-Wert in `disabled` den Neuwurf.
			return picked if picked != Type.NONE else Type.KICK
		4:
			if rng.randi() % 16 < 3:
				var disease := _pick_disease(rng, disabled)
				return disease if disease != Type.NONE else Type.OVERDRIVE
			return Type.NONE
	return Type.NONE


static func _pick_weighted_special(rng: RandomNumberGenerator, disabled: Array) -> int:
	var total := 0
	for t: int in SPECIAL_WEIGHTS:
		if t not in disabled:
			total += int(SPECIAL_WEIGHTS[t])
	if total <= 0:
		return Type.NONE
	var r := rng.randi() % total
	var acc := 0
	for t: int in SPECIAL_WEIGHTS:
		if t in disabled:
			continue
		acc += int(SPECIAL_WEIGHTS[t])
		if r < acc:
			return t
	return Type.NONE


static func _pick_disease(rng: RandomNumberGenerator, disabled: Array) -> int:
	var pool: Array[int] = []
	for d in ALL_DISEASES:
		if d not in disabled:
			pool.append(d)
	if pool.is_empty():
		return Type.NONE
	return pool[rng.randi() % pool.size()]
