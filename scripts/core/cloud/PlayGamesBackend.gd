class_name PlayGamesBackend
extends CloudBackend
## 안드로이드용 구글 플레이 게임즈 서비스(로그인 + Saved Games/Snapshots) 브리지.
##
## 실제 동작에는 Godot Android 플러그인이 필요합니다(빌드 시 포함).
## 권장: "godot-play-game-services" (https://github.com/Iakmds/godot-play-game-services)
##
## 플러그인마다 싱글톤/메서드/시그널 이름이 다르므로, 아래 상수만 본인 플러그인에 맞게
## 매핑하면 됩니다. 싱글톤이 없으면 available()=false로 안전하게 비활성화됩니다.

# ── 플러그인 매핑(사용하는 플러그인에 맞게 수정) ──────────────────────────
const SINGLETON_SIGNIN := "GodotPlayGameServices"   # 로그인/인증 싱글톤 이름
const SINGLETON_SNAPSHOTS := "GodotPlayGameServices" # Saved Games(Snapshots) 싱글톤 이름
const SNAPSHOT_FILENAME := "lifegame_main"           # 클라우드 세이브 파일명
# 메서드 이름(플러그인 API에 맞게)
const M_SIGN_IN := "signIn"
const M_LOAD_SNAPSHOT := "loadSnapshot"
const M_SAVE_SNAPSHOT := "saveSnapshot"
# 시그널 이름(플러그인 API에 맞게)
const S_SIGN_IN_SUCCESS := "sign_in_success"     # (account_id: String)
const S_SIGN_IN_FAILED := "sign_in_failed"
const S_SNAPSHOT_LOADED := "snapshot_loaded"     # (filename: String, content: String)
const S_SNAPSHOT_SAVED := "snapshot_saved"
# ────────────────────────────────────────────────────────────────────────

var _signin: Object = null
var _snapshots: Object = null

func _init() -> void:
	if Engine.has_singleton(SINGLETON_SIGNIN):
		_signin = Engine.get_singleton(SINGLETON_SIGNIN)
	if Engine.has_singleton(SINGLETON_SNAPSHOTS):
		_snapshots = Engine.get_singleton(SINGLETON_SNAPSHOTS)
	_connect_if(_signin, S_SIGN_IN_SUCCESS, _on_sign_in_success)
	_connect_if(_signin, S_SIGN_IN_FAILED, _on_sign_in_failed)
	_connect_if(_snapshots, S_SNAPSHOT_LOADED, _on_snapshot_loaded)
	_connect_if(_snapshots, S_SNAPSHOT_SAVED, _on_snapshot_saved)

func available() -> bool:
	return _signin != null

func provider_name() -> String:
	return "google_play_games"

func sign_in() -> void:
	if not available():
		sign_in_finished.emit(false, "", "")
		return
	if _signin.has_method(M_SIGN_IN):
		_signin.call(M_SIGN_IN)
	else:
		push_warning("PlayGamesBackend: 로그인 메서드(%s)를 찾지 못했습니다." % M_SIGN_IN)
		sign_in_finished.emit(false, "", "")

func download() -> void:
	if _snapshots != null and _snapshots.has_method(M_LOAD_SNAPSHOT):
		_snapshots.call(M_LOAD_SNAPSHOT, SNAPSHOT_FILENAME)
	else:
		download_finished.emit(false, "")

func upload(data: String) -> void:
	if _snapshots != null and _snapshots.has_method(M_SAVE_SNAPSHOT):
		_snapshots.call(M_SAVE_SNAPSHOT, SNAPSHOT_FILENAME, data, "LifeGame 저장")
	else:
		upload_finished.emit(false)

# ── 플러그인 콜백 ────────────────────────────────────────────────────────
func _on_sign_in_success(account_id: String = "player") -> void:
	sign_in_finished.emit(true, account_id, "Google Player")

func _on_sign_in_failed() -> void:
	sign_in_finished.emit(false, "", "")

func _on_snapshot_loaded(_filename: String, content: String = "") -> void:
	download_finished.emit(true, content)

func _on_snapshot_saved(_filename: String = "") -> void:
	upload_finished.emit(true)

func _connect_if(obj: Object, sig: String, cb: Callable) -> void:
	if obj != null and obj.has_signal(sig) and not obj.is_connected(sig, cb):
		obj.connect(sig, cb)
