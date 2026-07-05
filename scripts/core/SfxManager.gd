extends Node
## 효과음/BGM 재생 + 음소거 설정. Events.sfx 신호 및 직접 호출로 재생한다.

const SFX_NAMES := ["hit", "crit", "hurt", "heal", "coin", "button",
	"victory", "defeat", "sparkle", "ding", "fanfare",
	"levelup", "craft", "harvest", "equip"]
const CFG_PATH := "user://settings.cfg"

var sfx_on: bool = true
var bgm_on: bool = true

var _streams: Dictionary = {}       # name -> AudioStream
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _bgm: AudioStreamPlayer
var _bgm_tracks: Dictionary = {}     # name -> AudioStream
var _bgm_current := ""

func _ready() -> void:
	for n in SFX_NAMES:
		var s = load("res://assets/sfx/%s.wav" % n)
		if s: _streams[n] = s
	# 효과음 동시재생용 풀
	for i in 6:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_players.append(p)
	# BGM
	_bgm = AudioStreamPlayer.new()
	_bgm.bus = "Master"
	_bgm.volume_db = -8.0
	add_child(_bgm)
	for n in ["town", "battle", "boss"]:
		var b = load("res://assets/bgm/%s.wav" % n)
		if b:
			if b is AudioStreamWAV:
				b.loop_mode = AudioStreamWAV.LOOP_FORWARD
				b.loop_end = b.data.size() / 2   # 16bit mono 샘플 수
			_bgm_tracks[n] = b
	_load_cfg()
	Events.sfx.connect(play)
	Events.achievement_unlocked.connect(func(_n): play("sparkle"))
	Events.quest_completed.connect(func(): play("ding"))
	Events.item_crafted.connect(func(_id): play("craft"))
	Events.crop_harvested.connect(func(_id, _qty): play("harvest"))
	if bgm_on:
		play_bgm("town")

## 백그라운드 전환 시 BGM 일시정지(배터리 절약 + 모바일 표준 동작), 복귀 시 재개.
func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			if _bgm:
				_bgm.stream_paused = true
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN:
			if _bgm and bgm_on:
				_bgm.stream_paused = false

func play_bgm(name: String) -> void:
	if name == _bgm_current and _bgm.playing:
		return
	_bgm_current = name
	if not bgm_on or not _bgm_tracks.has(name):
		return
	_bgm.stream = _bgm_tracks[name]
	_bgm.play()

func play(name: String) -> void:
	if not sfx_on or not _streams.has(name):
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _streams[name]
	p.play()

func ui_click() -> void:
	play("button")

func coin() -> void:
	play("coin")

func toggle_sfx() -> void:
	sfx_on = not sfx_on
	_save_cfg()
	Events.player_changed.emit()

func toggle_bgm() -> void:
	bgm_on = not bgm_on
	if bgm_on:
		var t := _bgm_current if _bgm_current != "" else "town"
		_bgm_current = ""
		play_bgm(t)
	else:
		_bgm.stop()
	_save_cfg()
	Events.player_changed.emit()

func set_text_scale(s: float) -> void:
	UiKit.text_scale = s
	_save_cfg()
	Events.player_changed.emit()

func set_reduce_motion(on: bool) -> void:
	UiKit.reduce_motion = on
	_save_cfg()
	Events.player_changed.emit()

func _load_cfg() -> void:
	var c := ConfigFile.new()
	if c.load(CFG_PATH) == OK:
		sfx_on = c.get_value("audio", "sfx", true)
		bgm_on = c.get_value("audio", "bgm", true)
		UiKit.text_scale = c.get_value("ui", "text_scale", 1.0)
		UiKit.reduce_motion = c.get_value("ui", "reduce_motion", false)

func _save_cfg() -> void:
	var c := ConfigFile.new()
	c.set_value("audio", "sfx", sfx_on)
	c.set_value("audio", "bgm", bgm_on)
	c.set_value("ui", "text_scale", UiKit.text_scale)
	c.set_value("ui", "reduce_motion", UiKit.reduce_motion)
	c.save(CFG_PATH)
