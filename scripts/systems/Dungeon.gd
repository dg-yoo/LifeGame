class_name Dungeon
extends RefCounted
## 랜덤 던전. 여러 층(몬스터) + 보스로 구성. 클리어 시 난이도에 비례해 명성 보상.

const PREFIX := ["잊혀진", "심연의", "고대", "저주받은", "안개낀", "수정", "그림자", "용암", "얼어붙은", "황혼의"]
const PLACE := ["지하 묘지", "광산", "신전", "탑", "동굴", "유적", "성채", "미궁", "숲", "협곡"]

var name: String
var difficulty: int          # 1~10
var floors: int
var monsters: Array          # 각 층 몬스터 데이터
var boss: Dictionary
var fame_reward: int
var cleared: bool = false

func _init(diff: int) -> void:
	difficulty = clampi(diff, 1, 12)
	name = "%s %s" % [PREFIX[randi() % PREFIX.size()], PLACE[randi() % PLACE.size()]]
	floors = 2 + randi() % 4 + int(difficulty / 3)
	fame_reward = difficulty * difficulty * 5 + 10
	monsters = []
	for i in floors:
		# 난이도에 맞춰 일반/네임드 섞기
		if randf() < 0.2 and difficulty >= 4:
			monsters.append(Database.random_monster("named"))
		else:
			monsters.append(Database.random_monster("normal"))
	boss = Database.random_monster("boss")
	if boss.is_empty():
		boss = Database.random_monster("named")

## 정해진 개수만큼 다양한 난이도의 던전 생성.
static func generate_set(count: int) -> Array:
	var out: Array = []
	for i in count:
		# 플레이어 작위/명성에 따라 난이도 범위 확장
		var max_diff := clampi(2 + Player.title_rank, 3, 12)
		out.append(Dungeon.new(1 + randi() % max_diff))
	out.sort_custom(func(a, b): return a.difficulty < b.difficulty)
	return out
