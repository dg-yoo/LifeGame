class_name Combat
extends RefCounted
## 턴제 전투 한 판을 관리. 사망은 없고 HP가 0이 되면 "기절"한다.
## 몬스터 능력치는 플레이어 전투력에 맞춰 러버밴딩 스케일된다.

const BASELINE_CP := 50.0   # 초반 플레이어 전투력 기준값

## 전투에서 실제 기술로 쓸 수 있는 액티브 스킬. (배운 스킬만 전투에 노출)
## act: damage(피해)/heal(회복)/buff_atk(공격강화)/buff_def(피해감소). mp: 소모 마나.
const ACTIVE_SKILLS := {
	"kn_slash":  {"act": "damage",   "mp": 8,  "power": 1.5},
	"kn_guard":  {"act": "buff_def", "mp": 6},
	"kn_master": {"act": "damage",   "mp": 14, "power": 2.2},
	"kn_aura":   {"act": "damage",   "mp": 12, "power": 2.1},
	"kn_force":  {"act": "damage",   "mp": 22, "power": 3.3},
	"mg_bolt":   {"act": "damage",   "mp": 6,  "power": 1.4},
	"mg_fire":   {"act": "damage",   "mp": 12, "power": 2.0},
	"mg_arch":   {"act": "damage",   "mp": 20, "power": 2.8},
	"el_summon": {"act": "damage",   "mp": 8,  "power": 1.5},
	"el_water":  {"act": "heal",     "mp": 12},
	"el_avatar": {"act": "damage",   "mp": 18, "power": 2.6},
	"ar_rapid":  {"act": "damage",   "mp": 8,  "power": 1.6},
	"ar_pierce": {"act": "damage",   "mp": 12, "power": 2.1},
	"tk_taunt":  {"act": "buff_def", "mp": 6},
	"hl_heal":   {"act": "heal",     "mp": 8},
	"hl_resur":  {"act": "heal",     "mp": 16},
	"bd_song":   {"act": "buff_atk", "mp": 8},
	"bd_lull":   {"act": "heal",     "mp": 10},
	"rg_stab":   {"act": "damage",   "mp": 6,  "power": 1.5},
	"rg_shadow": {"act": "damage",   "mp": 14, "power": 2.5},
	"pl_smite":  {"act": "damage",   "mp": 8,  "power": 1.7},
	"pl_aura":   {"act": "buff_def", "mp": 6},
	"pl_lay":    {"act": "heal",     "mp": 10},
	"al_bomb":   {"act": "damage",   "mp": 8,  "power": 1.7},
}

var dmg_buff: float = 1.0    # 공격 강화 배수(전투 중 누적)
var taken_buff: float = 1.0  # 받는 피해 배수(방어 강화 시 감소)
# UI 팝업용 마지막 결과
var last_damage: int = 0     # 적에게 준 피해
var last_crit: bool = false
var last_taken: int = 0      # 내가 받은 피해
var last_heal: int = 0       # 회복량
var poison_turns: int = 0    # 적 중독 잔여 턴
var poison_dmg: int = 0
var enemy_charging: bool = false  # 보스 분노 충전

## 플레이어가 현재 전투에서 쓸 수 있는 액티브 스킬 id 목록.
static func available_skills() -> Array:
	var out: Array = []
	for sid in ACTIVE_SKILLS:
		if Player.skill_level(sid) > 0:
			out.append(sid)
	return out

var monster: Dictionary
var ename: String
var ehp_max: int
var ehp: int
var eatk: int
var edef: int
var gold_reward: int
var fame_reward: int
var finished: bool = false
var player_won: bool = false

func _init(monster_data: Dictionary) -> void:
	monster = monster_data
	ename = monster.get("name", "몬스터")
	var scale := _world_scale()
	ehp_max = int(monster.get("hp", 30) * scale)
	ehp = ehp_max
	eatk = int(monster.get("atk", 5) * scale)
	edef = int(monster.get("def", 0) * scale)
	var g: Array = monster.get("gold", [5, 10])
	if g.size() < 2:
		g = [5, 10]   # 잘못된 데이터 방어
	gold_reward = int(randi_range(int(g[0]), int(g[1])) * _reward_scale())
	fame_reward = int(max(1, monster.get("fame", 1) * _fame_scale()))
	_apply_affix()
	Events.monster_encountered.emit(monster.get("id", ""))

var affix: String = ""   # 현재 전투 몬스터의 접두 수식(없으면 "")

## 일반 몬스터에 가끔 특별 수식이 붙는다(황금=골드↑, 사나운=공격↑, 거대=체력↑).
## 보스/레이드/네임드는 고유성 유지를 위해 적용하지 않는다.
func _apply_affix() -> void:
	if monster.get("boss", false) or monster.get("raid", false) or monster.get("named", false):
		return
	var r := randf()
	if r < 0.05:
		affix = "황금"
		ehp_max = int(ehp_max * 1.3); ehp = ehp_max
		gold_reward = int(gold_reward * 5.0)
		ename = "✨황금 %s" % ename
		Events.combat_log.emit("✨ 황금 %s 출현! 쓰러뜨리면 큰 골드를!" % monster.get("name", ename))
	elif r < 0.13:
		affix = "거대"
		ehp_max = int(ehp_max * 1.6); ehp = ehp_max
		gold_reward = int(gold_reward * 1.5)
		fame_reward += 1
		ename = "🪨거대 %s" % ename
		Events.combat_log.emit("🪨 거대한 %s가 나타났다!" % monster.get("name", ename))
	elif r < 0.21:
		affix = "사나운"
		eatk = int(eatk * 1.35)
		gold_reward = int(gold_reward * 1.4)
		ename = "🔥사나운 %s" % ename
		Events.combat_log.emit("🔥 사나운 %s가 으르렁댄다!" % monster.get("name", ename))

## 플레이어가 강해질수록 몬스터도 어느 정도 따라오되, 일반 사냥은 점점 수월해져
## 성장의 보람을 느끼게 한다(지수<1이라 플레이어가 우위). 보스·네임드는 더 가파르게 따라와 도전 유지.
func _world_scale() -> float:
	var cp := Player.combat_power()
	var exp := 0.55   # 일반: 완만 — 성장할수록 안정적으로 승리
	if monster.get("raid", false):
		exp = 0.66
	elif monster.get("boss", false):
		exp = 0.68
	elif monster.get("named", false):
		exp = 0.62
	return max(1.0, pow(cp / BASELINE_CP, exp))

func _reward_scale() -> float:
	return max(1.0, pow(Player.combat_power() / BASELINE_CP, 0.4))

## 명성도 성장에 따라 완만히 증가(고정값이면 후반 작위 진행이 멈춤). 골드보다 더 완만하게.
func _fame_scale() -> float:
	return max(1.0, pow(Player.combat_power() / BASELINE_CP, 0.32))

func _offense() -> int:
	return max(Player.attack(), Player.magic())

func _roll_crit() -> bool:
	return randf() * 100.0 < Player.crit_chance()

## 기본 행동: "attack" | "potion". 한 턴 진행 후 적이 반격.
func player_action(action: String) -> void:
	if finished:
		return
	match action:
		"attack":
			_do_player_hit(1.0)
		"potion":
			if Player.item_count("potion_small") > 0:
				Player.remove_item("potion_small")
				var amt := 50 + Player.heal_power()
				Player.hp = min(Player.max_hp(), Player.hp + amt)
				Events.combat_log.emit("물약 사용 — HP +%d" % amt)
			else:
				Events.combat_log.emit("물약이 없습니다!")
				return
	_after_player_turn()

## 배운 액티브 스킬 사용. 마나 부족 시 행동 불가(턴 소모 안 함).
func use_skill(skill_id: String) -> void:
	if finished:
		return
	var meta: Dictionary = ACTIVE_SKILLS.get(skill_id, {})
	if meta.is_empty():
		return
	var cost := int(meta.get("mp", 0))
	if Player.mp < cost:
		Events.combat_log.emit("마나가 부족합니다! (필요 %d)" % cost)
		return
	Player.mp -= cost
	var name: String = Database.skill(skill_id).get("name", "스킬")
	var lvl := Player.skill_level(skill_id)
	match meta.get("act", ""):
		"damage":
			var power := float(meta.get("power", 1.5)) + 0.05 * lvl
			_do_player_hit(power, true, name)
			if randf() < 0.25 and ehp > 0:
				poison_turns = 3
				poison_dmg = int(_offense() * 0.2)
				Events.combat_log.emit("☠️ %s에게 중독을 걸었다!" % ename)
		"heal":
			var amt := int((Player.heal_power() + 25) * (1.0 + 0.12 * lvl))
			Player.hp = min(Player.max_hp(), Player.hp + amt)
			last_heal = amt
			Events.sfx.emit("heal")
			Events.combat_log.emit("✨ %s — HP +%d" % [name, amt])
		"buff_atk":
			dmg_buff *= 1.25
			Events.combat_log.emit("🔥 %s! 공격력이 상승했다 (x%.2f)" % [name, dmg_buff])
		"buff_def":
			taken_buff = max(0.4, taken_buff * 0.8)
			Events.combat_log.emit("🛡️ %s! 받는 피해가 감소했다" % name)
	_after_player_turn()

const PET_EMOJI := {"cat": "🐱", "dog": "🐶", "slime": "🟢", "bird": "🐦",
	"fox": "🦊", "rabbit": "🐰", "dragon": "🐲"}

func _after_player_turn() -> void:
	if ehp <= 0:
		_win()
		return
	_pet_assist()
	if ehp <= 0:
		_win()
		return
	_enemy_turn()

## 펫이 가끔 추가 공격으로 거들어준다(귀엽고 든든하게).
func _pet_assist() -> void:
	if Player.pet == "" or finished:
		return
	if randf() > 0.3:
		return
	var dmg := int(max(1, _offense() * 0.45))
	ehp = max(0, ehp - dmg)
	last_damage = dmg; last_crit = false
	Events.sfx.emit("hit")
	Events.combat_log.emit("%s 펫이 거들었다! %d 피해" % [PET_EMOJI.get(Player.pet, "🐾"), dmg])

func _do_player_hit(mult: float, skill: bool = false, label: String = "") -> void:
	var dmg := int(max(1, _offense() * mult * dmg_buff - edef * 0.5))
	var crit := _roll_crit()
	if crit:
		dmg = int(dmg * 1.8)
	ehp = max(0, ehp - dmg)
	last_damage = dmg; last_crit = crit
	Events.sfx.emit("crit" if crit else "hit")
	var tag := ("✨%s — " % label) if skill else ""
	Events.combat_log.emit("%s%s에게 %d 피해%s" % [
		tag, ename, dmg, "  ✨치명타!" if crit else ""])

func _enemy_turn() -> void:
	if finished:
		return
	# 중독 피해 먼저
	if poison_turns > 0 and ehp > 0:
		ehp = max(0, ehp - poison_dmg)
		poison_turns -= 1
		Events.combat_log.emit("☠️ 중독 피해 %d" % poison_dmg)
		if ehp <= 0:
			_win()
			return
	var is_strong: bool = monster.get("boss", false) or monster.get("named", false) or monster.get("raid", false)
	# 분노 충전 → 다음 턴 강타
	if enemy_charging:
		enemy_charging = false
		var dmg2 := int(max(1, (eatk * 2.0 - Player.defense() * 0.6) * taken_buff))
		Player.hp = max(0, Player.hp - dmg2)
		last_taken = dmg2
		Events.sfx.emit("crit")
		Events.combat_log.emit("💢 %s의 분노의 일격! %d 피해" % [ename, dmg2])
		if Player.hp <= 0: _lose()
		return
	if is_strong and randf() < 0.22:
		enemy_charging = true
		Events.combat_log.emit("⚡ %s가 기운을 모으는 중...! (다음 턴 강타)" % ename)
		return
	var dmg := int(max(1, (eatk - Player.defense() * 0.6) * taken_buff))
	Player.hp = max(0, Player.hp - dmg)
	last_taken = dmg
	Events.sfx.emit("hurt")
	Events.combat_log.emit("%s의 공격! %d 피해" % [ename, dmg])
	if Player.hp <= 0:
		_lose()

func _win() -> void:
	finished = true
	player_won = true
	gold_reward = int(gold_reward * Player.pet_gold_mult())
	# 계절 보너스: 여름 전투 골드 +10%, 가을 명성 +10%
	var season := Economy.season()
	if season == 1:
		gold_reward = int(gold_reward * 1.1)
	if season == 2:
		fame_reward = int(round(fame_reward * 1.1))
	Player.add_gold(gold_reward)
	if Player.pet != "":
		Player.pet_bond += 1
	Player.add_fame(fame_reward)
	Player.add_skill_points(1 + int(monster.get("fame", 1) / 4))
	Player.add_proficiency(Player.current_job, 2.0)
	if affix == "황금":
		StatsManager.bump("golden_kills")
	if monster.get("boss", false) or monster.get("raid", false):
		Events.sfx.emit("fanfare")
	else:
		Events.sfx.emit("victory")
	Events.combat_log.emit("🎉 승리! +%dG, 명성 +%d, SP 획득" % [gold_reward, fame_reward])
	Events.monster_defeated.emit(monster.get("id", ""), monster.get("named", false))
	_drop_loot()

func _lose() -> void:
	finished = true
	player_won = false
	# 사망 없음: 기절 후 마을에서 회복. 약간의 골드만 손실.
	var loss := int(Player.gold * 0.05)
	Player.add_gold(-loss)
	Player.hp = int(Player.max_hp() * 0.5)
	Events.sfx.emit("defeat")
	Events.combat_log.emit("😵 기절했습니다... 마을에서 회복합니다. (-%dG)" % loss)

func _drop_loot() -> void:
	for entry in monster.get("loot", []):
		var iid: String = entry[0]
		var chance: float = entry[1]
		if randf() < chance:
			Player.add_item(iid, 1)
			Events.combat_log.emit("📦 획득: %s" % Database.item(iid).get("name", iid))
