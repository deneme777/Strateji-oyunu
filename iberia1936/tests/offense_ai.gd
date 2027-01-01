extends SceneTree
## v0.24 testi (west): tarafsiz ulkeye hat (savas bekleme), savas ilaniyla yurume, tarz, planlama bonusu,
## gorus ayrintisi, YZ taarruzu, kayit/yukleme.
##   godot --headless --path . --script tests/offense_ai.gd

const REP := 1
const NAC := 2

var fails: int = 0
var world

func _check(ok: bool, what: String) -> void:
	print(("  OK    " if ok else "  HATA  ") + what)
	if not ok:
		fails += 1

func _step(hours: int) -> void:
	for i in range(hours):
		if not world.pending_event.is_empty():
			world.resolve_event(0)
		world.step_hour()

func _init() -> void:
	var ws := load("res://src/sim/world.gd")
	var O := load("res://src/sim/offense.gd")
	world = ws.new()
	world.load_data("west")
	world.player_side = NAC
	# 1) Belcika/Hollanda topragina hat
	var front: Array = O.front_enemy(world, NAC, true)
	var target: int = -1
	for p in front:
		if O.future_enemy(world, int(p), NAC):
			target = int(p)
			break
	_check(target != -1, "tarafsiz komsu bolge cephede gorunuyor")
	_check(world.offense_valid_target(NAC, target), "tarafsiz bolge hedef olabilir")
	var ids: Array = []
	for u in world.divisions.values():
		if u.side == NAC and u.alive and not u.embarked and ids.size() < 12:
			ids.append(u.id)
	# v0.46.14: v0.33'ten beri her birlik bir orduya bagli gelir; ayirip yeni ordu kur.
	world.cmd_remove_from_army(ids)
	var aid: int = world.cmd_create_army(ids, NAC)
	var res: Dictionary = world.cmd_offense_plan(aid, [target])
	_check(bool(res["ok"]) and bool(res["waiting"]), "plan kuruldu ve savas bekliyor")
	if not bool(res["ok"]) or not world.offenses.has(aid):
		print("offense_ai: plan kurulamadi (" + String(res.get("msg", "")) + "), test durduruldu")
		quit(1)
		return
	# 2) planlama bonusu birikir
	_step(48)
	var bonus: float = float(world.offense_of(aid).get("bonus", 0.0))
	_check(bonus > 0.02, "planlama bonusu birikti (%.2f)" % bonus)
	# 3) tarz
	world.cmd_army_set_stance(aid, 2)
	_check(world.army_stance(aid) == 2, "tarz Agresif")
	# 4) yurut: savas yokken toplanir
	var ex: Dictionary = world.cmd_offense_execute(aid)
	_check(bool(ex["ok"]) and bool(ex["waiting"]), "savas beklerken birlikler toplaniyor")
	_step(24)
	_check(bool(world.offense_of(aid)["active"]) and world.neutral_state("BEL") == "neutral", "savas ilanina dek plan bekliyor")
	_check(not world.offense_detail(aid).is_empty(), "gorus ayrintisi var")
	# 5) kayit / yukleme
	_check(world.save_game(), "kaydedildi")
	var w2 = ws.new()
	w2.load_data("west")
	w2.player_side = NAC
	_check(w2.load_game() and w2.offenses.has(aid) and bool(w2.offenses[aid]["waiting"]), "bekleyen plan yuklendi")
	_check(w2.army_stance(aid) == 2 and float(w2.offenses[aid]["bonus"]) > 0.0, "tarz ve bonus korundu")
	# 6) savas ilani: taarruz kendiliginden yurur
	world.pp[NAC] = 200.0
	var tag: String = String(world.provs[target]["country"])
	_check(world.cmd_declare_war(NAC, tag) == "", "savas ilan edildi: " + tag)
	_step(6)
	var P: Dictionary = world.offense_of(aid)
	_check(P.is_empty() or not bool(P["waiting"]), "plan artik beklemiyor")
	_step(24 * 10)
	_check(int(world.ctrl[target]) == NAC or world.offenses.has(aid), "taarruz hedefe ulasti ya da suruyor")
	# 7) YZ: iki taraf da YZ iken Almanya taarruz eder
	var w3 = ws.new()
	w3.load_data("west")
	w3.player_side = REP
	world = w3
	var made: int = 0
	var active_seen: bool = false
	for day in range(60):
		_step(24)
		for a in w3.offenses.keys():
			if int(w3.offenses[a]["side"]) == NAC:
				made += 1
				if bool(w3.offenses[a]["active"]):
					active_seen = true
	_check(made > 0, "YZ Almanya taarruz hatti cizdi")
	_check(active_seen, "YZ Almanya taarruzu yuruttu")
	print("TAARRUZ YZ TESTI: ", "BASARILI" if fails == 0 else "SORUN VAR (%d)" % fails)
	quit(0 if fails == 0 else 1)
