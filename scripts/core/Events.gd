extends Node
## 전역 시그널 버스. 시스템 간 결합도를 낮추기 위해 모든 주요 이벤트를 여기로 흘려보낸다.

signal player_changed                      # 골드/명성/스탯 등 무엇이든 바뀌면
signal inventory_changed
signal gold_changed(new_gold: int)
signal fame_changed(new_fame: int)
signal title_changed(title_id: String)
signal job_changed(job_id: String)
signal skill_changed(skill_id: String, level: int)

signal day_passed(day: int)
signal quarter_passed(quarter: int, trend_id: String)
signal season_changed(season: int)         # 봄/여름/가을/겨울 전환
signal market_updated

signal toast(text: String)                 # 화면 상단 안내 메시지
signal combat_log(text: String)

# 퀘스트 진행 추적용 이벤트
signal monster_defeated(monster_id: String, is_named: bool)
signal monster_encountered(monster_id: String)
signal item_obtained(item_id: String)
signal item_crafted(item_id: String)
signal crop_harvested(item_id: String, qty: int)
signal gold_earned(amount: int)
signal quests_changed
signal quest_completed
signal dungeon_cleared
signal arena_won
signal achievement_unlocked(name: String)
signal stats_changed
signal pass_changed                 # 시즌 패스 포인트/단계 변동

signal sfx(name: String)            # 효과음 재생 요청

# 앱 생명주기(안드로이드 멀티태스킹)
signal app_paused                   # 백그라운드 전환/포커스 아웃
signal app_resumed(elapsed_secs: int)   # 복귀 — 자리 비운 시간(초)
