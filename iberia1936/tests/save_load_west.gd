extends SceneTree
## West senaryosu kayit/yukleme testi (ordu durumu + saat + birlikler + savunma hatlari korunmali)
##   godot --headless --path . --script tests/save_load_west.gd

const NAC := 2

var world

func _init() -> void:
	var ws := load("res://src/sim/world.gd")
	world = ws.new()
	world.load_data("west")
	world.player_side = NAC
	while world.date_key() < "1940-05-10":
		if not world.pending_event.is_empty():
			world.resolve_event(0)
		world.step_hour()
	world.cmd_declare_war(NAC, "NED")
	world.cmd_declare_war(NAC, "BEL")
	world.cmd_declare_war(NAC, "LUX")
	var gpz: int = -1
	for aid in world.armies.keys():
		if String(world.armies[aid]["name"]).begins_with("Panzergruppe"):
			gpz = aid
	if gpz == -1:
		print("HATA: Panzergruppe bulunamadi")
		quit(1)
		return
	world.cmd_army_attack(gpz, true)
	for i in range(10 * 24):
		if not world.pending_event.is_empty():
			world.resolve_event(0)
		world.step_hour()
	var hour_saved: int = world.hour
	var units_saved: int = world.count_units(NAC)
	var lines_saved: int = world.def_lines.size()
	world.save_game()
	print("kaydedildi: hour=", hour_saved, " NAC birlik=", units_saved)
	var world2 = ws.new()
	world2.load_data("west")
	world2.player_side = NAC
	var okl: bool = world2.load_game()
	print("load_game ok=", okl, " hour=", world2.hour)
	var ok: bool = okl and world2.hour == hour_saved
	if world2.count_units(NAC) != units_saved:
		print("HATA: birlik sayisi eslesmiyor")
		ok = false
	if not world2.army_attack_on(gpz):
		print("HATA: ordu durumu (saldiri emri) korunmadi")
		ok = false
	if world2.def_lines.size() != lines_saved:
		print("HATA: savunma hatti sayisi eslesmiyor (%d != %d)" % [world2.def_lines.size(), lines_saved])
		ok = false
	for i in range(5 * 24):
		if not world2.pending_event.is_empty():
			world2.resolve_event(0)
		world2.step_hour()
	print("yukleme sonrasi 5 gun: tarih=", world2.date_key(), " NAC il=", world2.count_provinces(NAC), " birlik=", world2.count_units(NAC))
	print("KAYIT/YUKLEME TESTI: ", "BASARILI" if ok else "SORUN VAR")
	quit(0 if ok else 1)
