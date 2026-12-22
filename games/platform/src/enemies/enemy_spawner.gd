class_name EnemySpawner
extends RefCounted
## Builds an enemy from a room data entry: {"type": ..., "x": ..., "y": ..., optional overrides such
## as "range" or "facing"}. Walkers stand on (x, y); flyers are centred there.


static func create(entry: Dictionary) -> Enemy:
	var at := Vector2(entry["x"], entry["y"])
	var extra := entry.duplicate()
	for key: String in ["type", "x", "y"]:
		extra.erase(key)
	match entry["type"]:
		"hollow_soldier":
			return HollowSoldier.new(at, extra)
		"rifleman":
			return Rifleman.new(at, extra)
		"carrion_bat":
			return CarrionBat.new(at, extra)
		"shield_sentinel":
			return ShieldSentinel.new(at, extra)
		"shield_soldier":
			return ShieldSoldier.new(at, extra)
		"grenadier":
			return Grenadier.new(at, extra)
		"gate_warden":
			return GateWarden.new(at, extra)
		"mg_gunner":
			return MgGunner.new(at, extra)
	push_error("Unknown enemy type: %s" % entry["type"])
	return null
