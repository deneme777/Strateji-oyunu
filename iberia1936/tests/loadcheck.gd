extends SceneTree
## world.gd ayrica yukleme kontrolu — ayrintili parse hatasi icin.
func _init() -> void:
        var s = load("res://src/sim/world.gd")
        if s == null:
                print("LOAD FAILED")
                quit(1)
        else:
                print("LOAD OK")
                quit(0)
