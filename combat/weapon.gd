class_name Weapon
extends Resource
## Weapon definition. Instances live as .tres under combat/data/weapons/.
## Drives both melee and ranged/thrown behaviour via `weapon_type`.

enum WeaponType { MELEE, THROWN, RANGED }

@export var id: String = ""
@export var display_name: String = ""
@export var weapon_type: WeaponType = WeaponType.MELEE
@export var damage: float = 10.0
@export var attack_speed: float = 1.0     # attacks per second
@export var attack_range: float = 2.0
@export var noise: float = 1.0            # 0 = silent, 1 = loud (attracts enemies)
@export var uses_ammo: bool = false
@export var ammo_item_id: String = ""

@export_group("Damage-over-time")
@export var dot_damage: float = 0.0       # per second
@export var dot_duration: float = 0.0     # seconds

func is_ranged() -> bool:
	return weapon_type == WeaponType.RANGED or weapon_type == WeaponType.THROWN

func is_silent() -> bool:
	return noise <= 0.01
