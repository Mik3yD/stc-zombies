extends RefCounted
## Weapon stats. Spread is in degrees. Damage is per bullet (per pellet for shotguns).
## "pap" is the name the weapon gets after Pack-a-Punch.

const DATA := {
	"m1911": {"name": "M1911", "pap": "Kennedy Station Special", "damage": 40, "head": 2.5, "mag": 8, "reserve": 80,
		"rpm": 400, "auto": false, "reload": 1.6, "spread": 0.8, "pellets": 1, "color": Color(0.32, 0.32, 0.35)},
	"m14": {"name": "M14", "pap": "Progress Ave Piercer", "damage": 100, "head": 2.5, "mag": 8, "reserve": 96,
		"rpm": 360, "auto": false, "reload": 2.0, "spread": 0.4, "pellets": 1, "color": Color(0.45, 0.3, 0.18)},
	"double_barrel": {"name": "Double Barrel", "pap": "Twin Towers of Pharmacy", "damage": 60, "head": 1.5, "mag": 2, "reserve": 60,
		"rpm": 300, "auto": false, "reload": 2.6, "spread": 5.0, "pellets": 8, "color": Color(0.4, 0.26, 0.15)},
	"mp5": {"name": "MP5", "pap": "Line 3 Express", "damage": 45, "head": 2.0, "mag": 30, "reserve": 150,
		"rpm": 800, "auto": true, "reload": 2.2, "spread": 1.4, "pellets": 1, "color": Color(0.15, 0.15, 0.17)},
	"remington": {"name": "Remington 870", "pap": "Brimley Bruiser", "damage": 70, "head": 1.5, "mag": 6, "reserve": 60,
		"rpm": 85, "auto": false, "reload": 3.0, "spread": 4.5, "pellets": 8, "color": Color(0.2, 0.2, 0.2)},
	"ak47": {"name": "AK-47", "pap": "Kingston Road Kalash", "damage": 110, "head": 2.5, "mag": 30, "reserve": 180,
		"rpm": 600, "auto": true, "reload": 2.5, "spread": 1.6, "pellets": 1, "color": Color(0.5, 0.32, 0.16)},
	"spas12": {"name": "SPAS-12", "pap": "Bluffs Breaker", "damage": 90, "head": 1.5, "mag": 8, "reserve": 64,
		"rpm": 240, "auto": false, "reload": 3.2, "spread": 4.0, "pellets": 8, "color": Color(0.12, 0.12, 0.12)},
	"python": {"name": "Python", "pap": "Rouge Valley Roarer", "damage": 300, "head": 2.0, "mag": 6, "reserve": 60,
		"rpm": 180, "auto": false, "reload": 3.0, "spread": 0.5, "pellets": 1, "color": Color(0.7, 0.7, 0.72)},
	"m60": {"name": "M60", "pap": "Ellesmere Eliminator", "damage": 130, "head": 2.0, "mag": 100, "reserve": 400,
		"rpm": 550, "auto": true, "reload": 5.0, "spread": 2.2, "pellets": 1, "color": Color(0.25, 0.28, 0.2)},
	"barrett": {"name": "Barrett .50", "pap": "Scarborough Skyline", "damage": 1000, "head": 3.0, "mag": 10, "reserve": 50,
		"rpm": 90, "auto": false, "reload": 3.5, "spread": 0.1, "pellets": 1, "color": Color(0.22, 0.22, 0.24)},
	"plasma_popper": {"name": "Plasma Popper", "pap": "Popcorn Apocalypse", "damage": 1000, "head": 1.0, "mag": 20, "reserve": 160,
		"rpm": 180, "auto": false, "reload": 3.0, "spread": 0.3, "pellets": 1, "color": Color(0.1, 0.9, 0.4),
		"splash": 3.0, "splash_damage": 800},
}

## Weapons the Mystery Box can give.
const BOX_POOL := ["ak47", "spas12", "python", "m60", "barrett", "plasma_popper", "mp5", "m14", "remington", "double_barrel"]

static func get_stats(id: String) -> Dictionary:
	return DATA[id]

static func display_name(id: String, upgraded: bool) -> String:
	return DATA[id]["pap"] if upgraded else DATA[id]["name"]

static func max_mag(id: String, upgraded: bool) -> int:
	var m: int = DATA[id]["mag"]
	return int(ceil(m * 1.5)) if upgraded and m > 2 else m

static func max_reserve(id: String, upgraded: bool) -> int:
	var r: int = DATA[id]["reserve"]
	return r * 2 if upgraded else r
