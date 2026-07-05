extends Node
## 세이브/로딩. 로컬(JSON, user://saves) + 선택적 클라우드 동기화(구글 플레이 게임즈).
## 로그인하면 클라우드와 로컬을 saved_unix(저장 시각)로 비교해 더 최신본을 사용한다.

const SAVE_DIR := "user://saves"
const SAVE_VERSION := 1

var account_id: String = "guest"
var account_name: String = "게스트"
var signed_in: bool = false
var syncing: bool = false
var last_saved_unix: int = 0     # 마지막으로 불러온 세이브의 저장 시각(오프라인 보상용)

var _cloud: CloudBackend

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	_cloud = PlayGamesBackend.new()
	if not _cloud.available():
		_cloud = CloudBackend.new()   # 게스트(로컬 전용)
	_cloud.sign_in_finished.connect(_on_sign_in_finished)
	_cloud.download_finished.connect(_on_download_finished)
	_cloud.upload_finished.connect(_on_upload_finished)
	# 주기 자동 저장(90초, 조용히)
	var t := Timer.new()
	t.wait_time = 90.0
	t.autostart = true
	t.timeout.connect(func(): save_game("main", true))
	add_child(t)

var _bg_unix: int = 0    # 백그라운드 진입 시각(복귀 정산 기준)

func _is_test() -> bool:
	var args := OS.get_cmdline_user_args()
	return "selftest" in args or "shots" in args or "soak" in args

## 앱 종료/백그라운드/포커스 아웃/복귀 등 모바일 생명주기 처리.
## - 백그라운드 진입: 즉시 저장(데이터 유실 방지) + 진입 시각 기록
## - 복귀: 자리 비운 시간을 계산해 app_resumed 신호로 알림(오프라인 정산용)
func _notification(what: int) -> void:
	if _is_test():
		return
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, \
		NOTIFICATION_WM_GO_BACK_REQUEST, NOTIFICATION_WM_CLOSE_REQUEST:
			if _bg_unix == 0:
				_bg_unix = int(Time.get_unix_time_from_system())
			save_game("main", true)
			Events.app_paused.emit()
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN:
			if _bg_unix > 0:
				var elapsed := int(Time.get_unix_time_from_system()) - _bg_unix
				_bg_unix = 0
				if elapsed > 1:
					Events.app_resumed.emit(elapsed)

func _slot_path(slot: String) -> String:
	return "%s/%s_%s.json" % [SAVE_DIR, account_id, slot]

func _build_payload() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"saved_at": Time.get_datetime_string_from_system(),
		"saved_unix": int(Time.get_unix_time_from_system()),
		"account": account_id,
		"player": Player.to_dict(),
		"economy": Economy.to_dict(),
		"quests": QuestManager.to_dict(),
		"stats": StatsManager.to_dict(),
	}

## 구버전 세이브를 현재 스키마로 이관. 필드 추가는 각 from_dict의 기본값이
## 처리하므로, 여기서는 버전 간 구조 변경만 명시적으로 다룬다.
func _migrate(data: Dictionary) -> Dictionary:
	var v := int(data.get("version", 1))
	if v > SAVE_VERSION:
		# 더 최신 빌드에서 만든 세이브 — 알 수 없는 필드는 무시하고 최대한 로드
		push_warning("미래 버전(%d) 세이브 로드 — 일부 기능이 제한될 수 있음" % v)
	# 향후 마이그레이션 예시:
	# if v < 2: data["player"]["new_field"] = ...
	data["version"] = SAVE_VERSION
	return data

func _apply_payload(data: Dictionary) -> void:
	data = _migrate(data)
	Player.from_dict(data.get("player", {}))
	Economy.from_dict(data.get("economy", {}))
	QuestManager.from_dict(data.get("quests", {}))
	StatsManager.from_dict(data.get("stats", {}))
	Events.player_changed.emit()

# ====================================================================
#  로컬 세이브
# ====================================================================
func save_game(slot: String = "main", quiet: bool = false) -> bool:
	var payload := _build_payload()
	var ok := _write_local(slot, payload)
	if ok and slot == "main":
		last_saved_unix = int(payload.get("saved_unix", 0))   # 오프라인 보상 기준 시각 갱신
	if ok and slot != "auto" and not quiet:
		Events.toast.emit("저장 완료 💾")
	# 로그인 상태면 메인 슬롯을 클라우드에도 업로드
	if ok and signed_in and slot == "main":
		_cloud.upload(JSON.stringify(payload))
	return ok

## 원자적 저장: 임시 파일에 쓰고 검증한 뒤 교체한다.
## 백그라운드 강제 종료가 쓰기 도중에 발생해도 기존 세이브가 손상되지 않는다.
func _write_local(slot: String, payload: Dictionary) -> bool:
	var path := _slot_path(slot)
	var tmp := path + ".tmp"
	var text := JSON.stringify(payload, "  ")
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		Events.toast.emit("저장 실패: %s" % error_string(FileAccess.get_open_error()))
		return false
	f.store_string(text)
	f.flush()
	f.close()
	# 쓴 내용이 정상 파싱되는지 검증(부분 기록/디스크 오류 방어)
	var verify = JSON.parse_string(FileAccess.get_file_as_string(tmp))
	if not (verify is Dictionary):
		DirAccess.remove_absolute(tmp)
		Events.toast.emit("저장 검증 실패 — 기존 세이브 유지")
		return false
	# 기존 본을 .bak으로 백업한 뒤 임시본을 정식 경로로 교체
	if FileAccess.file_exists(path):
		var bak := path + ".bak"
		if FileAccess.file_exists(bak):
			DirAccess.remove_absolute(bak)
		DirAccess.rename_absolute(path, bak)
	DirAccess.rename_absolute(tmp, path)
	return true

func _try_read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	# JSON 인스턴스로 파싱 — 손상 파일이어도 콘솔에 ERROR를 찍지 않고 조용히 복구 경로로.
	var j := JSON.new()
	if j.parse(FileAccess.get_file_as_string(path)) != OK:
		return {}
	return j.data if j.data is Dictionary else {}

## 정식 본이 없거나 손상되면 백업(.bak)으로 자동 복구한다.
func _read_local(slot: String) -> Dictionary:
	var path := _slot_path(slot)
	var data := _try_read(path)
	if data.is_empty():
		var bak := _try_read(path + ".bak")
		if not bak.is_empty():
			push_warning("세이브 손상 — 백업본으로 복구")
			return bak
	return data

func load_game(slot: String = "main") -> bool:
	var data := _read_local(slot)
	if data.is_empty():
		Events.toast.emit("저장 파일이 없습니다.")
		return false
	last_saved_unix = int(data.get("saved_unix", 0))
	_apply_payload(data)
	Events.toast.emit("불러오기 완료 ✨")
	return true

func has_save(slot: String = "main") -> bool:
	var path := _slot_path(slot)
	return FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak")

func delete_save(slot: String = "main") -> void:
	var path := _slot_path(slot)
	var existed := false
	for p in [path, path + ".bak", path + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
			existed = true
	if existed:
		Events.toast.emit("저장 파일 삭제됨")

# ====================================================================
#  구글 로그인 + 클라우드 동기화
# ====================================================================
func sign_in_google() -> void:
	if not _cloud.available():
		Events.toast.emit("이 빌드에서는 구글 로그인을 사용할 수 없습니다(안드로이드 빌드 + 플러그인 필요). 게스트로 진행합니다.")
		return
	syncing = true
	Events.toast.emit("구글 로그인 중...")
	_cloud.sign_in()

func sign_out() -> void:
	_cloud.sign_out()
	signed_in = false
	account_id = "guest"
	account_name = "게스트"
	Events.player_changed.emit()
	Events.toast.emit("로그아웃했습니다.")

func sync_now() -> void:
	if not signed_in:
		Events.toast.emit("로그인 후 동기화할 수 있습니다.")
		return
	syncing = true
	Events.toast.emit("클라우드 동기화 중...")
	_cloud.download()

func _on_sign_in_finished(success: bool, id: String, name: String) -> void:
	if not success:
		syncing = false
		Events.toast.emit("구글 로그인 실패. 게스트로 진행합니다.")
		Events.player_changed.emit()
		return
	# 게스트 세이브를 새 계정으로 이관(최초 로그인 시)
	var guest_main := "%s/guest_main.json" % SAVE_DIR
	signed_in = true
	account_id = id if id != "" else "player"
	account_name = name if name != "" else "Google Player"
	if not has_save("main") and FileAccess.file_exists(guest_main):
		var g = JSON.parse_string(FileAccess.get_file_as_string(guest_main))
		if g is Dictionary:
			_write_local("main", g)
	Events.player_changed.emit()
	Events.toast.emit("로그인 성공: %s" % account_name)
	# 클라우드와 비교 동기화
	_cloud.download()

func _on_download_finished(success: bool, data: String) -> void:
	syncing = false
	if not success or data.strip_edges() == "":
		# 클라우드에 세이브가 없으면 로컬을 업로드
		if signed_in and has_save("main"):
			_cloud.upload(JSON.stringify(_read_local("main")))
		return
	var cloud = JSON.parse_string(data)
	if not (cloud is Dictionary):
		return
	var local := _read_local("main")
	var cloud_t := int(cloud.get("saved_unix", 0))
	var local_t := int(local.get("saved_unix", 0))
	if cloud_t > local_t:
		_write_local("main", cloud)
		_apply_payload(cloud)
		Events.toast.emit("클라우드 세이브를 불러왔습니다. ☁️")
	elif local_t > cloud_t:
		_cloud.upload(JSON.stringify(local))
		Events.toast.emit("로컬 세이브를 클라우드에 올렸습니다. ☁️")
	else:
		Events.toast.emit("이미 최신 상태입니다. ✨")

func _on_upload_finished(success: bool) -> void:
	if not success:
		push_warning("클라우드 업로드 실패")

## 마지막 저장 시각 + 백업 존재 여부(운영성/안심용 표시).
func last_saved_label() -> String:
	var d := _read_local("main")
	if d.is_empty():
		return "저장 없음"
	var when := String(d.get("saved_at", "?"))
	var has_bak := FileAccess.file_exists(_slot_path("main") + ".bak")
	return "%s%s" % [when, "  ·  백업 있음 🛡" if has_bak else ""]

func provider_label() -> String:
	if not _cloud.available():
		return "로컬 전용(게스트)"
	return "구글 플레이 게임즈"
