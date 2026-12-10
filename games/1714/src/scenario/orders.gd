class_name Orders
extends RefCounted
## Helpers that turn the player's choices into the systems' calls, for the HUD and for tests.
## Every function returns "" on success or a refusal code; Loc.t("refusal." + code) is its text.


## Builds an inner defense (barricade, retrenchment, traverse) behind a work: the free cell nearest
## to the work's x, as close behind the wall as the zone allows. Refuses with the reason the nearest
## candidate gave if nothing fits (no materials, no labour, no room).
static func build_behind(forts: Fortifications, type: String, sector_x: float) -> String:
	var cell := forts.cell_size()
	var zx: Array = forts.cfg.grid.zone_x
	var zz: Array = forts.cfg.grid.zone_z
	var cx0 := floori(sector_x / cell)
	var cols := int(ceil((float(zx[1]) - float(zx[0])) / cell))
	var rows_top := floori(float(zz[1]) / cell) - 1
	var rows_bottom := ceili(float(zz[0]) / cell)
	var last := "outside_zone"
	for k in cols:
		var dx := ((k + 1) >> 1) if k % 2 == 1 else -(k >> 1)   # 0, +1, -1, +2, -2 ...
		for row in range(rows_top, rows_bottom - 1, -1):
			var why := forts.can_place(type, Vector2i(cx0 + dx, row), 0)
			match why:
				"":
					return "" if forts.place(type, Vector2i(cx0 + dx, row), 0) != "" else "unknown"
				"occupied", "blocked_landmark", "outside_zone":
					if last == "outside_zone":
						last = why
				_:
					return why   # a cost or labour refusal: no cell will do better
	return last


## Sends the named squads on a night raid against a parallel (Army.sortie).
static func sortie(army: Army, squad_ids: Array, parallel: String) -> String:
	return army.sortie(squad_ids, parallel)


## Posts every squad of the list to a sector or the reserve; stops at the first refusal.
static func post_all(army: Army, squad_ids: Array, to: String) -> String:
	for id in squad_ids:
		var why := army.post(id, to)
		if why != "":
			return why
	return ""
