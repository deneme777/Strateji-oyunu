extends Node
## Hafif ses efekti (SFX) ve arkaplan muzigi yoneticisi (autoload gerektirmez).

const SFX_DIR := "res://assets/audio/sfx/"
const MUSIC_DIR := "res://assets/audio/music/"

var _streams: Dictionary = {}
var _pool: Array = []
var _pool_i: int = 0
var _music: AudioStreamPlayer
var _playlist: Array = []
var _track_i: int = 0
var sfx_enabled: bool = true
var music_enabled: bool = true
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	for i in range(6):
		var p := AudioStreamPlayer.new()
		p.volume_db = -7.0
		add_child(p)
		_pool.append(p)
	for nm in ["ui_click", "ui_open", "army_select", "army_move", "army_attack", "build_done", "air_order"]:
		var path: String = SFX_DIR + nm + ".wav"
		if ResourceLoader.exists(path):
			_streams[nm] = load(path)
	_music = AudioStreamPlayer.new()
	_music.volume_db = -14.0
	_music.finished.connect(_next_track)
	add_child(_music)
	_scan_music()
	if not _playlist.is_empty() and music_enabled:
		_play_track(0)

func play(nm: String, vol_db: float = -7.0, jitter: float = 0.04) -> void:
	if not sfx_enabled or not _streams.has(nm) or _pool.is_empty():
		return
	var p: AudioStreamPlayer = _pool[_pool_i]
	_pool_i = (_pool_i + 1) % _pool.size()
	p.stream = _streams[nm]
	p.volume_db = vol_db
	p.pitch_scale = 1.0 + _rng.randf_range(-jitter, jitter)
	p.play()

func _scan_music() -> void:
	_playlist.clear()
	var seen: Dictionary = {}
	var da := DirAccess.open(MUSIC_DIR)
	if da == null:
		return
	da.list_dir_begin()
	var fn: String = da.get_next()
	while fn != "":
		if not da.current_is_dir():
			var clean: String = fn
			if clean.ends_with(".import"):
				clean = clean.substr(0, clean.length() - 7)
			elif clean.ends_with(".remap"):
				clean = clean.substr(0, clean.length() - 6)
			var low: String = clean.to_lower()
			if low.ends_with(".opus"):
				push_warning("Godot .opus desteklemiyor; gercek .ogg (Vorbis) veya .mp3 olarak cevir: " + clean)
			elif low.ends_with(".ogg") or low.ends_with(".mp3") or low.ends_with(".wav"):
				var fp: String = MUSIC_DIR + clean
				if not seen.has(fp):
					seen[fp] = true
					_playlist.append(fp)
		fn = da.get_next()
	da.list_dir_end()
	_playlist.sort()

func _is_real_mp3(bytes: PackedByteArray) -> bool:
	if bytes.size() < 4:
		return false
	# ID3 etiketi
	if bytes[0] == 0x49 and bytes[1] == 0x44 and bytes[2] == 0x33:
		return true
	# MPEG frame sync (0xFF 0xE0..0xFF)
	if bytes[0] == 0xFF and (bytes[1] & 0xE0) == 0xE0:
		return true
	return false

func _is_ogg(bytes: PackedByteArray) -> bool:
	return bytes.size() >= 4 and bytes[0] == 0x4F and bytes[1] == 0x67 and bytes[2] == 0x67 and bytes[3] == 0x53

func _load_music_stream(fp: String) -> AudioStream:
	# 1) Godot tarafindan ice aktarilmis (.import) dosya varsa once onu dene
	if FileAccess.file_exists(fp + ".import") or FileAccess.file_exists(fp + ".remap"):
		var res := ResourceLoader.load(fp, "AudioStream")
		if res is AudioStream:
			return res
	# 2) Import edilmemis dosya icin guvenli magic-byte kontrolu + byte-buffer fallback
	if not FileAccess.file_exists(fp):
		return null
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(fp)
	if bytes.size() < 16:
		return null
	# Eger dosya uzantisi .mp3 ama icerigi M4A/AAC/WebM/Opus ise Godot C++ hatasi vermeden uyar ve atla
	if _is_ogg(bytes):
		var txt_head: String = bytes.slice(0, min(64, bytes.size())).get_string_from_ascii()
		if txt_head.find("OpusHead") != -1:
			push_warning("Dosya icerigi Opus (Godot desteklemiyor), Vorbis .ogg veya gercek .mp3 olarak yeniden kodla: " + fp)
			return null
		var ogg := AudioStreamOggVorbis.load_from_buffer(bytes)
		return ogg
	if _is_real_mp3(bytes):
		var mp3 := AudioStreamMP3.new()
		mp3.data = bytes
		if mp3.data.is_empty():
			push_warning("MP3 cozulemedi (bozuk veya desteklenmeyen kodlama): " + fp)
			return null
		return mp3
	push_warning("Gecerli MP3/Ogg Vorbis dosyasi degil (muhtemelen uzantisi degistirilmis M4A/Opus): " + fp)
	return null

func _play_track(idx: int) -> void:
	if _playlist.is_empty():
		return
	for attempt in range(_playlist.size()):
		var ti: int = (idx + attempt) % _playlist.size()
		var fp: String = String(_playlist[ti])
		var st: AudioStream = _load_music_stream(fp)
		if st != null:
			_track_i = ti
			_music.stream = st
			_music.play()
			return

func _next_track() -> void:
	if music_enabled and not _playlist.is_empty():
		_play_track(_track_i + 1)
