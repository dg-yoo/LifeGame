# 📱 안드로이드 빌드 & 구글 로그인/클라우드 세이브 설정

LifeGame을 안드로이드 APK/AAB로 빌드하고, **구글 플레이 게임즈** 로그인 + **클라우드 세이브(Saved Games)** 를 연결하는 절차입니다.

> 코드는 이미 준비돼 있습니다(`scripts/core/SaveManager.gd`, `scripts/core/cloud/`).
> 플러그인 싱글톤만 감지되면 자동으로 동작하고, 없으면 **로컬 전용(게스트)** 으로 안전하게 떨어집니다.

---

## 0. ⭐ 가장 쉬운 방법 — GitHub Actions 자동 빌드 (PC 불필요)

이 저장소에는 `.github/workflows/android.yml` 가 포함돼 있어, **GitHub에 푸시하면 클라우드에서 APK가 자동 빌드**됩니다. (GitHub 러너에 Android SDK가 기본 탑재되어 별도 설정 불필요.)

1. 코드를 GitHub 저장소에 푸시 (또는 GitHub 웹에서 업로드)
2. 저장소 **Actions** 탭 → "Build Android APK" 실행 결과 클릭 (자동 실행됨, 수동 실행도 가능)
3. 빌드 완료 후 하단 **Artifacts → `LifeGame-APK`** 다운로드 → 압축 풀면 `LifeGame.apk`
4. 폰으로 그 APK를 옮겨 설치 (출처 불명 앱 설치 허용 필요)

> 폰 브라우저에서 GitHub Actions 결과 페이지를 열어 아티팩트를 바로 받을 수도 있습니다.
> 이 방식은 **디버그 서명** APK입니다(개인 설치용). 스토어 배포는 아래 릴리스 서명 절차를 따르세요.

---

---

## 1. 빌드 환경 준비

1. **Godot 4.3** + **Android Export Templates** 설치
   - Godot: `Editor > Manage Export Templates > Download and Install`
2. **Android Studio**(또는 command-line tools)로 SDK 설치
   - Godot: `Editor > Editor Settings > Export > Android` 에서 `sdk path`, `debug keystore` 지정
3. 본 저장소에는 `export_presets.cfg`(Android 프리셋, Gradle 빌드 on)가 포함돼 있습니다.
   - `package/unique_name`은 `com.dgyoo.lifegame` — 본인 도메인으로 바꾸세요.

### APK 빌드
```bash
godot --headless --export-debug "Android" build/LifeGame.apk
# 릴리스(서명 키 설정 후)
godot --headless --export-release "Android" build/LifeGame.aab
```

### 릴리스 서명 키
```bash
keytool -genkey -v -keystore release.keystore -alias lifegame \
        -keyalg RSA -keysize 2048 -validity 10000
```
> `*.keystore`는 `.gitignore`로 커밋 제외됩니다. Editor Settings 또는 환경변수로 경로/비밀번호를 지정하세요.

---

## 2. 구글 플레이 게임즈 서비스 설정

1. **Google Play Console** → 새 앱 등록 → **Play Games Services** 구성
2. OAuth 동의 화면 + 자격증명(게임 서버/안드로이드 클라이언트) 생성
   - 패키지명(`com.dgyoo.lifegame`)과 **서명 키 SHA-1** 등록
3. **Saved Games(Snapshots)** 기능 켜기 (클라우드 세이브용)
4. 테스터 계정 추가(출시 전 로그인 테스트)

---

## 3. Godot Android 플러그인 연결

권장 플러그인: **[godot-play-game-services](https://github.com/Iakmds/godot-play-game-services)** (로그인 + Snapshots 지원)

1. 플러그인의 `addons/` 와 Android 라이브러리를 프로젝트에 추가
2. 빌드 시 플러그인을 활성화(`Project > Export > Android > Plugins`)
3. 플러그인이 노출하는 **싱글톤/메서드/시그널 이름**을
   `scripts/core/cloud/PlayGamesBackend.gd` 상단 상수에 맞춰 매핑:

```gdscript
const SINGLETON_SIGNIN := "GodotPlayGameServices"
const M_SIGN_IN := "signIn"
const M_LOAD_SNAPSHOT := "loadSnapshot"
const M_SAVE_SNAPSHOT := "saveSnapshot"
const S_SIGN_IN_SUCCESS := "sign_in_success"
const S_SNAPSHOT_LOADED := "snapshot_loaded"
# ... 플러그인 문서의 실제 이름으로 교체
```

`Engine.has_singleton(SINGLETON_SIGNIN)` 이 true가 되면 게임 내 **시스템 탭 → 구글 로그인 / 클라우드 동기화** 버튼이 실제로 작동합니다.

---

## 4. 동작 방식 (구현 요약)

- **로그인**: `SaveManager.sign_in_google()` → 백엔드 `sign_in()` → 성공 시 계정 설정 + 게스트 세이브 이관 + 클라우드 비교 동기화
- **동기화 규칙**: 로컬/클라우드 세이브의 `saved_unix`(저장 시각)를 비교해 **더 최신본**을 적용. 한쪽만 있으면 그쪽을 채택/업로드
- **자동 업로드**: 로그인 상태에서 메인 슬롯 저장 시 클라우드에도 업로드
- **플러그인 없음/PC**: `available()=false` → 로컬 전용 게스트 모드로 안전하게 동작

---

## 5. 체크리스트

- [ ] Export Templates 설치
- [ ] SDK / debug keystore 지정
- [ ] `package/unique_name` 변경 + SHA-1 등록
- [ ] Play Games Services + Snapshots 활성화
- [ ] 플러그인 추가 및 `PlayGamesBackend.gd` 상수 매핑
- [ ] 실제 기기에서 로그인 → 저장 → 재설치 후 클라우드 복원 테스트
