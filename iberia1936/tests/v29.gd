extends SceneTree
## v0.29 testi (west): saldiri altindaki ile geri cekilme yok, ana vatan baskentsiz de ikmalli,
## baskent guvenli ana karaya tasinir, gunlukte taraf adlari.
##   godot --headless --path . --script tests/v29.gd

const REP := 1
const NAC := 2

var fails: int = 0
var world

func _check(ok: bool, what: String) -> void:
	print(("  OK    " if ok else "  HATA  ") + what)
	if not ok:
		fails += 1

func _init() -> void:
	var ws := load("res://src/sim/world.gd")
	var J := load("res://src/sim/journal.gd")
	world = ws.new()
	world.load_data("west")
	world.player_side = NAC
	_check(J.short_name(world, REP) == "FRA" and J.short_name(world, NAC) == "ALM", "gunlukte taraf adlari FRA / ALM")
	# 1) geri cekilme: saldiri altindaki komsu secilmez
	var d = null
	for u in world.divisions.values():
		if u.side == REP and u.alive and world._retreat_dest(u) != -1:
			d = u
			break
	var dest: int = world._retreat_dest(d)
	var foe = null
	for u2 in world.divisions.values():
		if u2.side == NAC and u2.alive:
			foe = u2
			break
	foe.attack_target = dest
	_check(world._retreat_dest(d) != dest, "saldiri altindaki ile cekilinmiyor")
	foe.attack_target = -1
	# 2) baskent kusatilsa da ana vatan ikmalli
	# v0.46.14: _compute_linked'in "savas yokken her yer ikmalli" kurali (has_real_combat)
	# nedeniyle kuşatma testi icin savas bayragini acikca aciyoruz.
	world.war_started = true
	var cap: int = int(world.sides[REP]["capital"])
	for nb in world.provs[cap]["neighbors"]:
		if not world.provs[int(nb)]["blocked"]:
			world.ctrl[int(nb)] = NAC
	world._compute_linked()
	_check(not world.is_linked(REP, cap), "tek basina kalan baskent kusatilmis")
	var far: int = -1
	var bd: float = -1.0
	for p in range(1, world.provs.size()):
		if world.ctrl[p] == REP and not world.provs[p]["blocked"] and p != cap:
			var dd: float = (world.provs[p]["label"] - world.provs[cap]["label"]).length()
			if dd > bd:
				bd = dd
				far = p
	_check(world.is_linked(REP, far), "ana vatan baskentten kopsa da ikmalli")
	# 3) baskent guvenli ana karaya tasinir
	world.ctrl[cap] = NAC
	_check(world._relocate_capital(REP), "hukumet tasindi")
	var nc: int = int(world.sides[REP]["capital"])
	world._compute_linked()
	_check(world._comp[REP - 1][nc] == int(world._home_comp[REP - 1]) and world.is_linked(REP, nc), "yeni baskent ana karada: " + String(world.provs[nc]["name"]))
	print("V29 TESTI: ", "BASARILI" if fails == 0 else "SORUN VAR (%d)" % fails)
	quit(0 if fails == 0 else 1)
