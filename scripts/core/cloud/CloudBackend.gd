class_name CloudBackend
extends RefCounted
## 클라우드 세이브 백엔드의 공통 인터페이스.
## 플랫폼/제공자(구글 플레이 게임즈, Firebase 등)별 구현이 이 클래스를 상속한다.
## 기본 구현은 "사용 불가(게스트)"로 동작해 로컬 세이브만 쓰게 한다.

## 로그인 결과. (성공 여부, 계정 id, 표시 이름)
signal sign_in_finished(success: bool, account_id: String, account_name: String)
## 클라우드에서 받아온 세이브 문자열. 없으면 빈 문자열.
signal download_finished(success: bool, data: String)
## 업로드 완료.
signal upload_finished(success: bool)

## 이 기기/빌드에서 이 백엔드를 쓸 수 있는가?
func available() -> bool:
	return false

func provider_name() -> String:
	return "none"

## 비동기 로그인 시작. 완료 시 sign_in_finished 발신.
func sign_in() -> void:
	sign_in_finished.emit(false, "", "")

func sign_out() -> void:
	pass

## 클라우드 세이브 다운로드 시작. 완료 시 download_finished 발신.
func download() -> void:
	download_finished.emit(false, "")

## 클라우드 세이브 업로드 시작. 완료 시 upload_finished 발신.
func upload(_data: String) -> void:
	upload_finished.emit(false)
