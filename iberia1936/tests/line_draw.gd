extends SceneTree
## v0.22 savunma hatti arayuz/cizim testi:
##   godot --headless --path . --script tests/line_draw.gd
## 1) "Oto hat" ve "Tek sehir" dugmelerinin imzalari toggled sinyaliyle uyumlu (bool parametre);
##    eski 0-parametreli imzalar Godot 4'te hic cagrilmadigi icin Oto hat dugmesi oluyordu.
## 2) UI akisi: birlik sec -> tek bolgeye dokun -> Oto hat -> onayla => hat TUM siniri kapsar.
## 3) Overlay: ayni sinir kenarini kaplayan ikinci hat paralak kaydirilir; ilk hat noktalari degismez.

const NAC := 2
const REP := 1

var fails: int = 0

func _check(ok: bool, what: String) -> void:
        print(("  OK    " if ok else "  HATA  ") + what)
        if not ok:
                fails += 1

func _init() -> void:
        # dugumler agaca girdikten ve ilk kare dondukten sonra kur (viewport/camera hazir olsun)
        await process_frame
        await process_frame
        var ws := load("res://src/sim/world.gd")
        var world = ws.new()
        world.load_data("west")
        world.player_side = NAC

        # --- arayuz kurulumu (main.gd ile ayni sekilde)
        var view = Node2D.new()
        view.set_script(load("res://src/view/map_view.gd"))
        root.add_child(view)
        view.setup(world)
        var ui = CanvasLayer.new()
        ui.set_script(load("res://src/ui/ui.gd"))
        root.add_child(ui)
        ui.setup(world, view)

        # 1) imza kontrolu
        _check(Callable(ui, "_on_line_auto").get_argument_count() == 1, "Oto hat dugmesi 1 parametreli (toggled bool tasir)")
        _check(Callable(ui, "_on_line_single").get_argument_count() == 1, "Tek sehir dugmesi 1 parametreli (toggled bool tasir)")

        # 2) UI akisi: sec -> tek bolge -> oto hat -> onay
        var ids: Array = []
        for u in world.divisions.values():
                if u.side == NAC and u.alive and not u.embarked:
                        ids.append(int(u.id))
                        if ids.size() == 12:
                                break
        for id in ids:
                view.sel_units[int(id)] = true
        ui._line_begin()
        _check(bool(ui.line_draw), "hat cizim modu acildi")
        var cand: Dictionary = world.line_candidates(NAC)
        _check(cand.size() > 0, "aday sinir bolgeleri var (%d)" % cand.size())
        var pid: int = int(cand.keys()[0])
        ui._line_tap(pid)
        _check(ui.line_pick.size() == 1, "tek bolgeye dokunuldu")
        ui._on_line_auto(true)
        _check(bool(ui.line_auto), "Oto hat dugmesi modu acti")
        var draft: Array = ui._line_draft()
        _check(draft.size() > 1, "oto hat taslagi tek bolge degil (%d bolge)" % draft.size())
        ui._line_confirm()
        _check(not bool(ui.line_draw), "onaydan sonra cizim modu kapandi")
        # kurulan hattı ilk secilen birlikten bul
        var lid: int = -1
        for key in world.def_lines.keys():
                for uid in world.def_lines[key]["units"]:
                        if int(uid) == int(ids[0]):
                                lid = int(key)
                                break
                if lid != -1:
                        break
        _check(lid != -1, "yeni hat kaydedildi")
        if lid != -1:
                var L: Dictionary = world.def_lines[lid]
                _check(String(L["kind"]) == "auto", "hat turu 'auto' (Tek sehir degil)")
                _check(int(L["provs"].size()) == draft.size() and int(L["provs"].size()) > 1,
                        "kurulan hat oto hattin tamamini kapsiyor (%d bolge, tek sehir DEGIL)" % int(L["provs"].size()))

        # 3) overlay: ayni kenarlari kaplayan ikinci hat paralak kaydirilmali
        var ov = Node2D.new()
        ov.set_script(load("res://src/view/overlay.gd"))
        root.add_child(ov)
        ov.world = world
        ov._rebuild_lines()
        _check(int(ov._line_data.size()) >= 1, "overlay ilk hat cizdi (%d)" % int(ov._line_data.size()))
        var s0: PackedVector2Array = ov._line_data[ov._line_data.keys()[0]]["segs"]
        _check(s0.size() > 0, "ilk hatta kenar segmentleri var (%d nokta)" % s0.size())
        # ayni bolgelere ikinci hat (farkli birliklerle)
        var ids2: Array = []
        var um: Dictionary = world.line_unit_map()
        for u2 in world.divisions.values():
                if u2.side == NAC and u2.alive and not u2.embarked and not um.has(int(u2.id)):
                        ids2.append(int(u2.id))
                        if ids2.size() == 6:
                                break
        var L0: Dictionary = world.def_lines[lid]
        var res2: Dictionary = world.cmd_line_create(ids2, L0["provs"], "manual", "")
        _check(bool(res2["ok"]), "ust uste binen ikinci hat kuruldu: " + String(res2.get("msg", "")))
        ov._rebuild_lines()
        _check(int(ov._line_data.size()) == 2, "overlay iki hat verisi tasiyor (%d)" % int(ov._line_data.size()))
        if int(ov._line_data.size()) == 2:
                var s1: PackedVector2Array = ov._line_data[ov._line_data.keys()[1]]["segs"]
                _check(s1.size() == s0.size(), "iki hat ayni sayida segment (%d/%d)" % [s0.size(), s1.size()])
                var diff: int = 0
                var n: int = mini(s0.size(), s1.size())
                for i in range(n):
                        if s0[i].distance_squared_to(s1[i]) > 0.0001:
                                diff += 1
                _check(diff == n and n > 0, "ikinci hat TUM noktalarda paralak kaydirildi (%d/%d)" % [diff, n])

        print("CIZIM/ARAYUZ TESTI: ", "BASARILI" if fails == 0 else "SORUN VAR (%d)" % fails)
        quit(0 if fails == 0 else 1)
