extends RefCounted
class_name MagicItems

## Central definitions for collectible magical pitch items in Super Striker.

enum ItemType {
	NONE = 0,
	POWER_SURGE = 1,
	TITAN_SIZE = 2,
	GOAL_SHIELD = 3,
	BALL_MAGNET = 4,
	TURBO_BOOST = 5,
	FROST_TRAP = 6,
	SHOCKWAVE = 7,
}

const ALL_TYPES: Array[int] = [
	ItemType.POWER_SURGE,
	ItemType.TITAN_SIZE,
	ItemType.GOAL_SHIELD,
	ItemType.BALL_MAGNET,
	ItemType.TURBO_BOOST,
	ItemType.FROST_TRAP,
	ItemType.SHOCKWAVE,
]

const ITEM_DATA := {
	ItemType.POWER_SURGE: {
		"short_name": "POWER SURGE",
		"tooltip": "Supercharges ball strike power & launch speed this turn!",
		"primary": Color("#F59E2D"),
		"accent": Color("#FFE066"),
		"dark": Color("#C25E18"),
		"icon": "res://assets/sprites/icon_power_surge.png",
		"activation_sfx": "magic_power_surge",
	},
	ItemType.TITAN_SIZE: {
		"short_name": "TITAN SIZE",
		"tooltip": "Grows your squad into giant heavyweights this turn!",
		"primary": Color("#7A6BF0"),
		"accent": Color("#B8A9FF"),
		"dark": Color("#4C3CA8"),
		"icon": "res://assets/sprites/icon_titan_size.png",
		"activation_sfx": "magic_titan_size",
	},
	ItemType.GOAL_SHIELD: {
		"short_name": "GOAL SHIELD",
		"tooltip": "Raises a bouncy crystal barrier in front of your goal!",
		"primary": Color("#4ACAE0"),
		"accent": Color("#BDF4FF"),
		"dark": Color("#23849C"),
		"icon": "res://assets/sprites/icon_goal_shield.png",
		"activation_sfx": "magic_goal_shield",
	},
	ItemType.BALL_MAGNET: {
		"short_name": "BALL MAGNET",
		"tooltip": "Pulls the ball towards your nearest athlete this turn!",
		"primary": Color("#EC5D9A"),
		"accent": Color("#FFB0D2"),
		"dark": Color("#A82D65"),
		"icon": "res://assets/sprites/icon_ball_magnet.png",
		"activation_sfx": "magic_ball_magnet",
	},
	ItemType.TURBO_BOOST: {
		"short_name": "TURBO BOOST",
		"tooltip": "Supercharges your squad's launch speed & glide distance!",
		"primary": Color("#14D6A8"),
		"accent": Color("#9BFFEA"),
		"dark": Color("#0A8C72"),
		"icon": "res://assets/sprites/icon_turbo_boost.png",
		"activation_sfx": "magic_turbo_boost",
	},
	ItemType.FROST_TRAP: {
		"short_name": "FROST TRAP",
		"tooltip": "Chills rivals, slashing their launch speed this turn!",
		"primary": Color("#52A7F8"),
		"accent": Color("#D6F0FF"),
		"dark": Color("#2564B0"),
		"icon": "res://assets/sprites/icon_frost_trap.png",
		"activation_sfx": "magic_frost_trap",
	},
	ItemType.SHOCKWAVE: {
		"short_name": "SHOCKWAVE",
		"tooltip": "First hit unleashes a pulse that blasts nearby rivals away!",
		"primary": Color("#B8E62E"),
		"accent": Color("#F2FF9E"),
		"dark": Color("#6F9E12"),
		"icon": "res://assets/sprites/icon_shockwave.png",
		"activation_sfx": "magic_shockwave",
	},
}


const MAX_INVENTORY_SIZE := 4

static var _icon_cache: Dictionary = {}


static func get_info(item_type: int) -> Dictionary:
	if ITEM_DATA.has(item_type):
		return ITEM_DATA[item_type]
	return {}


static func get_short_name(item_type: int) -> String:
	var info := get_info(item_type)
	return str(info.get("short_name", ""))


static func get_tooltip(item_type: int) -> String:
	var info := get_info(item_type)
	return str(info.get("tooltip", ""))


static func get_activation_sfx(item_type: int) -> String:
	var info := get_info(item_type)
	return str(info.get("activation_sfx", "magic"))


static func get_primary_color(item_type: int) -> Color:
	var info := get_info(item_type)
	return info.get("primary", PopUITheme.YELLOW)


static func get_accent_color(item_type: int) -> Color:
	var info := get_info(item_type)
	return info.get("accent", PopUITheme.CREAM)


static func get_icon_texture(item_type: int) -> Texture2D:
	if _icon_cache.has(item_type):
		return _icon_cache[item_type]
	var info := get_info(item_type)
	var path: String = str(info.get("icon", ""))
	if not path.is_empty() and ResourceLoader.exists(path):
		var tex: Texture2D = load(path)
		_icon_cache[item_type] = tex
		return tex
	return null


static func pick_random_type(exclude_type: int = ItemType.NONE) -> int:
	var pool: Array[int] = []
	for t in ALL_TYPES:
		if t != exclude_type:
			pool.append(t)
	if pool.is_empty():
		return ALL_TYPES[randi() % ALL_TYPES.size()]
	return pool[randi() % pool.size()]
