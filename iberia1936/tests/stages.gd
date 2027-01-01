extends SceneTree
## v0.27 testi (west): cok asamali taarruz -- ikinci hat eklenir, birinci alininca ordu ona gecer, kayitta korunur.
##   godot --headless --path . --script tests/stages.gd

const REP := 1
const NAC := 2

var fails: int = 0
var world

func _check(ok: bool, what: String) -> void:
	print(("  OK    " if ok else "  HATA  ") + what)
	if not ok:
		fails += 1

func _take(p: int) -> void:
	for id in world.prov_units[p].duplicate():
		if world.divisions[id].side != NAC:
			world._kill(world.divisions[id], "test")
	world.ctrl[p] = NAC

func _init() -> void:
	var ws := load("res://src/sim/world.gd")
	var O := load("res://src/sim/offense.gd")
	world = ws.new()
	world.load_data("west")
	world.player_side = NAC
	var first: int = int(O.front_enemy(world, NAC)[0])
	var second: int = -1
	for nb in world.provs[first]["neighbors"]:
		if O.enemy_prov(world, int(nb), NAC) and not O.front_enemy(world, NAC).has(int(nb)):
			second = int(nb)
			break
	if second == -1:
		for nb2 in world.provs[first]["neighbors"]:
			if O.enemy_prov(world, int(nb2), NAC):
				second = int(nb2)
				break
	var ids: Array = []
	for u in world.divisions.values():
		if u.side == NAC and u.alive and not u.embarked and ids.size() < 12:
			ids.append(u.id)
	var aid: int = world.cmd_create_army(ids, NAC)
	_check(second != -1 and bool(world.cmd_offense_plan(aid, [first])["ok"]), "1. hat cizildi")
	_check(bool(world.cmd_offense_add_stage(aid, [second])["ok"]), "2. asama eklendi")
	_check(not bool(world.cmd_offense_add_stage(aid, [first])["ok"]), "onceki hattaki il tekrar eklenmez")
	_check(world.offense_of(aid)["next"].size() == 1 and world.offense_of(aid)["stage_geo"].size() == 1, "sirada 1 hat, oku hazir")
	_check(world.save_game(), "kaydedildi")
	var w2 = ws.new()
	w2.load_data("west")
	w2.player_side = NAC
	_check(w2.load_game() and w2.offenses.has(aid) and w2.offenses[aid]["next"].size() == 1, "asama kayittan yuklendi")
	_check(bool(world.cmd_offense_execute(aid)["ok"]), "taarruz basladi")
	_take(first)
	O.tick(world)
	var P: Dictionary = world.offense_of(aid)
	_check(not P.is_empty() and int(P["stage"]) == 2 and P["targets"] == [second] and P["next"].is_empty(), "1. hat alininca 2. asamaya gecti")
	_check(bool(P.get("active", false)), "taarruz suruyor")
	_take(second)
	O.tick(world)
	_check(not world.offenses.has(aid), "son hat alininca plan tamamlandi")
	print("ASAMA TESTI: ", "BASARILI" if fails == 0 else "SORUN VAR (%d)" % fails)
	quit(0 if fails == 0 else 1)
