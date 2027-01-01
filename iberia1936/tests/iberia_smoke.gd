extends SceneTree
## iberia senaryosu gerileme testi: yukle, 2 ay oynat, hatasiz ilerleme + ordu durumu kontrolu.
## (v0.24: rakip YZ de taarruz hatti cizip saldirir.)
##   godot --headless --path . --script tests/iberia_smoke.gd

const REP := 1
const NAC := 2

var world

func _init() -> void:
	var ws := load("res://src/sim/world.gd")
	world = ws.new()
	world.load_data("iberia")
	world.player_side = NAC
	print("iberia yuklendi: iller REP=", world.count_provinces(REP), " NAC=", world.count_provinces(NAC), " birlikler=", world.count_units(REP), "/", world.count_units(NAC))
	var max_hour: int = world.hour + 60 * 24
	var report_day: int = -1
	var errs: int = 0
	while not world.game_over and world.hour < max_hour:
		if not world.pending_event.is_empty():
			world.resolve_event(0)
		world.step_hour()
		var d: int = int(world.hour / 24)
		if d != report_day and d % 15 == 0:
			report_day = d
			print("%s | REP il=%d birlik=%d | NAC il=%d birlik=%d | bitti=%s kazanan=%d" % [
				world.date_key(), world.count_provinces(REP), world.count_units(REP),
				world.count_provinces(NAC), world.count_units(NAC), str(world.game_over), world.winner])
	print("\nSONUC: tarih=", world.date_key(), " bitti=", world.game_over, " kazanan=", world.winner)
	if world.count_provinces(REP) == 0 or world.count_provinces(NAC) == 0:
		print("HATA: bir taraf tamamen yok oldu (60 gunde beklenmez)")
		errs += 1
	# ordu durumu (alt panel): saldiri emri ver, 10 gun oynat, emir korunmali
	# v0.47: artik EN BUYUK NAC ordusu secilir — v0.47 taarruz yenilenmesiyle rakip YZ
	# cok daha etkili saldirdigi icin 1-2 birliklik artik ordu 10 gunde erasebiliyor;
	# ordu tamamen yok olursa emrin onunla kalmasi dogru davranistir, hata degil.
	var target_aid: int = -1
	var best_n: int = -1
	for aid in world.armies.keys():
		if int(world.armies[aid]["side"]) == NAC:
			var n: int = world.army_units(int(aid)).size()
			if n > best_n:
				best_n = n
				target_aid = int(aid)
	if target_aid == -1 or best_n <= 0:
		print("HATA: NAC ordusu yok")
		errs += 1
	else:
		world.cmd_army_attack(target_aid, true)
		for i in range(10 * 24):
			if not world.pending_event.is_empty():
				world.resolve_event(0)
			world.step_hour()
		if not world.armies.has(target_aid):
			print("NOT: ordu %d savasta tamamen imha oldu (%d birlikle basladi) — emir orduyla gitti, davranis dogru" % [target_aid, best_n])
		elif not world.army_attack_on(target_aid):
			print("HATA: saldiri emri kendiliginden kalkti")
			errs += 1
		else:
			print("ordu %d saldiri emri 10 gun sonra da duruyor" % target_aid)
	print(("IBERIA TESTI: BASARILI" if errs == 0 else "IBERIA TESTI: SORUN VAR"))
	quit(0 if errs == 0 else 1)
