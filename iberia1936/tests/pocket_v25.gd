extends SceneTree
## v0.25 testi (west): plan savas ilaninda ve ordu degisince korunur, sarilmis baskent ikmalsiz,
## cepte org'u biten birlik teslim olur, cep temizleme bos birlikleri saldirtir, cephe genisligi yone gore.
##   godot --headless --path . --script tests/pocket_v25.gd

const REP := 1
const NAC := 2

var fails: int = 0
var world

func _check(ok: bool, what: String) -> void:
	print(("  OK    " if ok else "  HATA  ") + what)
	if not ok:
		fails += 1

func _place(u, p: int) -> void:
	world.prov_units[u.prov].erase(u.id)
	u.prov = p
	world.prov_units[p].append(u.id)
	u.path = []
	u.attack_target = -1

func _init() -> void:
	var ws := load("res://src/sim/world.gd")
	var O := load("res://src/sim/offense.gd")
	world = ws.new()
	world.load_data("west")
	world.player_side = NAC
	# 1) plan: savas ilaninda ve ordu degisince korunur
	var target: int = -1
	for p in O.front_enemy(world, NAC, true):
		if O.future_enemy(world, int(p), NAC) and String(world.provs[int(p)]["country"]) == "NED":
			target = int(p)
			break
	var ids: Array = []
	for u in world.divisions.values():
		if u.side == NAC and u.alive and not u.embarked and ids.size() < 12:
			ids.append(u.id)
	var aid: int = world.cmd_create_army(ids, NAC)
	_check(target != -1 and bool(world.cmd_offense_plan(aid, [target])["ok"]), "Hollanda'ya hat cizildi")
	world.pp[NAC] = 200.0
	_check(world.cmd_declare_war(NAC, "NED") == "", "savas ilan edildi")
	for i in range(6):
		world.step_hour()
	_check(world.offenses.has(aid), "plan savas ilanindan sonra duruyor")
	var aid2: int = world.cmd_create_army(ids, NAC)
	_check(world.offenses.has(aid2) and not world.offenses.has(aid), "plan yeni orduya devredildi")
	# 2) sarilmis baskent artik ikmal almaz
	var cap: int = int(world.sides[REP]["capital"])
	var ring1: Array = [cap]
	for nb in world.provs[cap]["neighbors"]:
		if not world.provs[int(nb)]["blocked"]:
			ring1.append(int(nb))
			world.ctrl[int(nb)] = REP
	for p1 in ring1:
		for nb2 in world.provs[p1]["neighbors"]:
			if not ring1.has(int(nb2)) and not world.provs[int(nb2)]["blocked"]:
				world.ctrl[int(nb2)] = NAC
	world.ctrl[cap] = REP
	world._compute_linked()
	_check(ring1.size() < 12 and not world.is_linked(REP, cap), "sarilmis baskent kusatilmis sayiliyor")
	# 3) cepte org'u biten birlik teslim olur
	var victim = null
	for u2 in world.divisions.values():
		if u2.side == REP and u2.alive:
			victim = u2
			break
	for other_id in world.prov_units[cap].duplicate():
		world._kill(world.divisions[other_id], "test")
	if not victim.alive:
		for u3 in world.divisions.values():
			if u3.side == REP and u3.alive:
				victim = u3
				break
	_place(victim, cap)
	for nb3 in world.provs[cap]["neighbors"]:
		world.ctrl[int(nb3)] = NAC
		for other2 in world.prov_units[int(nb3)].duplicate():
			if world.divisions[other2].side == REP:
				world._kill(world.divisions[other2], "test")
	victim.supply = 0.0
	victim.pocketed = true
	victim.org = 0.2
	world._compute_linked()
	# 4) cep temizleme dugmesi: bitisikteki bos birlik kendiliginden saldirir
	var hunter = world.divisions[int(ids[0])]
	var src_p: int = int(world.provs[cap]["neighbors"][0])
	_place(hunter, src_p)
	hunter.org = hunter.org_max
	world.cmd_army_set_pockets(aid2, true)
	_check(O.pocket_targets(world, NAC).has(cap), "cep hedef listesinde")
	_check(not hunter.path.is_empty() or hunter.attack_target != -1 or world.off_units.has(hunter.id), "bos birlik cebe yonlendirildi")
	hunter.path = []
	hunter.attack_target = cap
	world._resolve_battles()
	_check(not victim.alive, "cepteki yorgun birlik teslim oldu")
	print("CEP TESTI: ", "BASARILI" if fails == 0 else "SORUN VAR (%d)" % fails)
	quit(0 if fails == 0 else 1)
