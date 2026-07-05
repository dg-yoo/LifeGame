#!/usr/bin/env python3
"""LifeGame 귀여운 도트 아트 스프라이트 + 효과음 생성기.
- 몬스터/플레이어: 파라메트릭 '큐트 크리처' 픽셀 아트 (id별 결정적)
- SFX/BGM: numpy 합성 WAV
출력: assets/sprites/, assets/sfx/, assets/bgm/
"""
import os, json, hashlib, colorsys, wave, struct, math
from PIL import Image, ImageDraw
import numpy as np

ROOT = os.environ.get("LIFEGAME_ROOT", "/home/user/LifeGame")
SPR = os.path.join(ROOT, "assets", "sprites")
SFX = os.path.join(ROOT, "assets", "sfx")
BGM = os.path.join(ROOT, "assets", "bgm")
for d in (SPR, SFX, BGM):
    os.makedirs(d, exist_ok=True)

G = 32          # 논리 그리드
SCALE = 6       # 업스케일 → 192px (선명한 픽셀)

def hsv(h, s, v):
    r, g, b = colorsys.hsv_to_rgb((h % 360) / 360.0, s, v)
    return (int(r * 255), int(g * 255), int(b * 255), 255)

# 키워드 → (색상hue, 특징) 매핑으로 알아보기 쉽게
KEY = {
    "slime": (110, dict(shape="slime")),
    "rat": (30, dict(ears="round")),
    "goblin": (95, dict(ears="point", horns=False)),
    "wolf": (210, dict(ears="point")),
    "orc": (100, dict(ears="point", tusks=True)),
    "skeleton": (50, dict(skull=True)),
    "golem": (25, dict(rock=True)),
    "harpy": (300, dict(wings=True)),
    "troll": (140, dict(tusks=True, ears="round")),
    "wraith": (270, dict(ghost=True)),
    "chimera": (20, dict(horns=True, wings=True)),
    "lich": (280, dict(skull=True, horns=True)),
    "minotaur": (15, dict(horns=True, tusks=True)),
    "wyvern": (190, dict(wings=True, horns=True)),
    "dragon": (5, dict(wings=True, horns=True, spikes=True)),
    "demon": (350, dict(horns=True, wings=True)),
    "orclord": (100, dict(ears="point", tusks=True, horns=True)),
    "kingslime": (130, dict(shape="slime", crown=True)),
}

def feats_for(mid):
    for k, (hue, f) in KEY.items():
        if k in mid:
            return hue, dict(f)
    h = int(hashlib.md5(mid.encode()).hexdigest(), 16)
    f = dict(
        shape="round",
        ears=["none", "round", "point"][h % 3],
        horns=bool((h >> 3) & 1),
        wings=bool((h >> 4) & 1),
        spikes=bool((h >> 5) & 1),
        tusks=bool((h >> 6) & 1),
    )
    return (h % 360), f

def px(d, x, y, c):
    d.rectangle([x, y, x, y], fill=c)

def disc(d, cx, cy, r, c):
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=c)

def draw_creature(mid):
    img = Image.new("RGBA", (G, G), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    hue, f = feats_for(mid)
    body = hsv(hue, 0.55, 0.95)
    dark = hsv(hue, 0.6, 0.62)
    light = hsv(hue, 0.32, 1.0)
    cx, cy = 16, 18

    # 날개(뒤)
    if f.get("wings"):
        wc = hsv(hue, 0.4, 0.85)
        d.polygon([(6, 14), (1, 9), (3, 19)], fill=wc)
        d.polygon([(26, 14), (31, 9), (29, 19)], fill=wc)

    # 뿔
    if f.get("horns"):
        d.polygon([(8, 6), (10, 0), (12, 7)], fill=dark)
        d.polygon([(24, 6), (22, 0), (20, 7)], fill=dark)

    # 귀
    if f.get("ears") == "round":
        disc(d, 9, 7, 3, body); disc(d, 23, 7, 3, body)
    elif f.get("ears") == "point":
        d.polygon([(7, 9), (9, 1), (13, 9)], fill=body)
        d.polygon([(25, 9), (23, 1), (19, 9)], fill=body)

    # 왕관
    if f.get("crown"):
        cc = hsv(48, 0.9, 1.0)
        d.polygon([(11, 4), (12, 1), (14, 4), (16, 1), (18, 4), (20, 1), (21, 4)], fill=cc)

    # 몸통
    if f.get("shape") == "slime":
        d.pieslice([4, 6, 28, 34], 180, 360, fill=body)
        d.rectangle([4, 18, 28, 26], fill=body)
        disc(d, cx, 22, 4, light)
    elif f.get("ghost"):
        d.pieslice([6, 6, 26, 26], 180, 360, fill=body)
        d.rectangle([6, 16, 26, 27], fill=body)
        for i, x in enumerate(range(6, 27, 5)):
            d.polygon([(x, 27), (x + 2, 31), (x + 4, 27)], fill=body)
    else:
        disc(d, cx, cy, 11, body)
        disc(d, cx, cy + 3, 7, light)

    # 가시
    if f.get("spikes"):
        for x in range(10, 23, 4):
            d.polygon([(x, 8), (x + 2, 3), (x + 4, 8)], fill=dark)

    # 눈 (큰 큐트 눈)
    for ex in (12, 20):
        disc(d, ex, 16, 2, (40, 40, 50, 255))
        px(d, ex - 1, 15, (255, 255, 255, 255))
    # 볼터치
    disc(d, 10, 20, 1, (255, 150, 170, 200))
    disc(d, 22, 20, 1, (255, 150, 170, 200))
    # 입 (미소)
    d.arc([14, 19, 18, 23], 0, 180, fill=(90, 60, 70, 255))

    # 엄니
    if f.get("tusks"):
        px(d, 13, 22, (255, 255, 255, 255)); px(d, 19, 22, (255, 255, 255, 255))

    # 해골
    if f.get("skull"):
        img = Image.new("RGBA", (G, G), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        disc(d, cx, cy, 10, (235, 235, 225, 255))
        d.rectangle([12, 24, 20, 30], fill=(235, 235, 225, 255))
        disc(d, 12, 17, 3, (30, 30, 40, 255))
        disc(d, 20, 17, 3, (30, 30, 40, 255))
        for x in range(13, 20, 2):
            d.line([x, 24, x, 30], fill=(120, 120, 120, 255))

    return img.resize((G * SCALE, G * SCALE), Image.NEAREST)

def draw_player():
    img = Image.new("RGBA", (G, G), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    skin = (255, 224, 200, 255)
    hair = (120, 80, 60, 255)
    cloth = hsv(280, 0.45, 0.95)
    # 머리
    disc(d, 16, 12, 8, skin)
    d.pieslice([8, 3, 24, 18], 180, 360, fill=hair)  # 앞머리
    d.rectangle([8, 3, 24, 8], fill=hair)
    # 눈/볼/입
    disc(d, 13, 13, 1, (50, 45, 60, 255)); disc(d, 19, 13, 1, (50, 45, 60, 255))
    disc(d, 11, 15, 1, (255, 150, 170, 200)); disc(d, 21, 15, 1, (255, 150, 170, 200))
    d.arc([14, 15, 18, 18], 0, 180, fill=(150, 90, 100, 255))
    # 몸/망토
    d.rectangle([10, 20, 22, 30], fill=cloth)
    d.polygon([(10, 20), (22, 20), (24, 31), (8, 31)], fill=cloth)
    disc(d, 16, 21, 1, hsv(48, 0.9, 1.0))  # 브로치
    return img.resize((G * SCALE, G * SCALE), Image.NEAREST)

# ---------- 스프라이트 출력 ----------
monsters = json.load(open(os.path.join(ROOT, "data", "monsters.json")))["monsters"]
for m in monsters:
    draw_creature(m["id"]).save(os.path.join(SPR, m["id"] + ".png"))
draw_player().save(os.path.join(SPR, "player.png"))
print("sprites:", len(monsters) + 1)

# ---------- 효과음 합성 ----------
RATE = 22050
def write_wav(name, samples):
    samples = np.clip(samples, -1, 1)
    data = (samples * 32767).astype("<i2").tobytes()
    with wave.open(os.path.join(SFX, name), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE)
        w.writeframes(data)

def tone(freq, dur, vol=0.5, decay=6.0, wave_t="sine"):
    t = np.linspace(0, dur, int(RATE * dur), False)
    if wave_t == "square":
        s = np.sign(np.sin(2 * np.pi * freq * t))
    elif wave_t == "tri":
        s = 2 * np.abs(2 * (t * freq - np.floor(t * freq + 0.5))) - 1
    else:
        s = np.sin(2 * np.pi * freq * t)
    return s * np.exp(-decay * t) * vol

def noise(dur, vol=0.5, decay=20.0):
    t = np.linspace(0, dur, int(RATE * dur), False)
    return np.random.uniform(-1, 1, t.shape) * np.exp(-decay * t) * vol

def seq(parts):
    return np.concatenate(parts) if parts else np.zeros(1)

def mix(*arrs):
    n = max(len(a) for a in arrs)
    out = np.zeros(n)
    for a in arrs:
        out[:len(a)] += a
    return out

write_wav("hit.wav", mix(noise(0.12, 0.5, 30), tone(180, 0.12, 0.4, 18, "square")))
write_wav("crit.wav", mix(noise(0.1, 0.4, 28), tone(320, 0.18, 0.5, 12, "square"), tone(640, 0.18, 0.3, 12)))
write_wav("hurt.wav", mix(tone(150, 0.18, 0.5, 10, "tri"), noise(0.08, 0.2, 30)))
write_wav("heal.wav", seq([tone(523, 0.09, 0.4, 8), tone(659, 0.09, 0.4, 8), tone(784, 0.16, 0.45, 6)]))
write_wav("coin.wav", seq([tone(988, 0.06, 0.4, 14, "square"), tone(1319, 0.12, 0.4, 12, "square")]))
write_wav("button.wav", tone(660, 0.05, 0.3, 25, "square"))
write_wav("victory.wav", seq([tone(523, 0.1, 0.45, 5), tone(659, 0.1, 0.45, 5), tone(784, 0.1, 0.45, 5), tone(1047, 0.28, 0.5, 4)]))
write_wav("defeat.wav", seq([tone(440, 0.14, 0.4, 5, "tri"), tone(349, 0.14, 0.4, 5, "tri"), tone(262, 0.32, 0.45, 4, "tri")]))
write_wav("sparkle.wav", seq([tone(1047, 0.05, 0.3, 12), tone(1319, 0.05, 0.3, 12), tone(1568, 0.12, 0.35, 9)]))
write_wav("ding.wav", seq([tone(784, 0.08, 0.4, 8), tone(1047, 0.2, 0.45, 6)]))
write_wav("fanfare.wav", seq([
    tone(523,0.12,0.5,4), tone(659,0.12,0.5,4), tone(784,0.12,0.5,4),
    mix(tone(1047,0.4,0.55,3), tone(659,0.4,0.3,3), tone(784,0.4,0.3,3))]))
write_wav("levelup.wav", seq([
    tone(523,0.08,0.4,8), tone(659,0.08,0.4,8), tone(784,0.08,0.4,8),
    tone(1047,0.1,0.45,5), tone(1319,0.22,0.5,4)]))
write_wav("craft.wav", mix(
    noise(0.06, 0.35, 40), tone(880,0.05,0.35,30,"square"),
    seq([np.zeros(int(RATE*0.09)), mix(noise(0.05,0.3,40), tone(1175,0.05,0.3,28,"square"))])))
write_wav("harvest.wav", seq([tone(659,0.07,0.35,10,"tri"), tone(880,0.07,0.35,9,"tri"), tone(1047,0.14,0.4,7,"tri")]))
write_wav("equip.wav", mix(tone(330,0.09,0.4,16,"square"), noise(0.05,0.25,45)))
print("sfx: 14")

# ---------- BGM: 부드러운 루프 ----------
def bgm():
    bpm = 96; beat = 60.0 / bpm
    # 귀여운 4코드 진행 (C - G - Am - F), 아르페지오 + 패드
    chords = [[262, 330, 392], [392, 494, 587], [440, 523, 659], [349, 440, 523]]
    out = []
    for ch in chords * 2:
        for i in range(4):
            n = ch[i % 3] * (2 if i == 3 else 1)
            arp = tone(n, beat, 0.18, 3.0, "tri")
            pad = sum(tone(f, beat, 0.05, 0.8) for f in ch)
            out.append(arp + pad)
    sig = seq(out)
    sig = sig / (np.max(np.abs(sig)) + 1e-6) * 0.6
    return sig
write_wav(os.path.join("..", "bgm", "town.wav"), bgm())

def battle_bgm():
    bpm = 132; beat = 60.0 / bpm
    # 긴장감 있지만 귀여운 단조 진행 (Am - F - C - G)
    chords = [[440, 523, 659], [349, 440, 523], [523, 659, 784], [392, 494, 587]]
    bass = [110, 87, 131, 98]
    out = []
    for ci, ch in enumerate(chords * 2):
        for i in range(4):
            n = ch[i % 3]
            arp = tone(n, beat, 0.16, 4.0, "square")
            bs = tone(bass[ci % 4], beat, 0.12, 2.0, "tri")
            out.append(mix(arp, bs))
    sig = seq(out)
    sig = sig / (np.max(np.abs(sig)) + 1e-6) * 0.55
    return sig
write_wav(os.path.join("..", "bgm", "battle.wav"), battle_bgm())

def boss_bgm():
    bpm = 150; beat = 60.0 / bpm
    # 웅장하고 긴박한 단조 (Dm - Bb - F - C), 빠른 베이스
    chords = [[294, 349, 440], [466, 587, 698], [349, 440, 523], [523, 659, 784]]
    bass = [73, 58, 87, 65]
    out = []
    for ci, ch in enumerate(chords * 2):
        for i in range(4):
            n = ch[i % 3] * (2 if i == 3 else 1)
            arp = tone(n, beat, 0.17, 4.5, "square")
            bs = mix(tone(bass[ci % 4], beat * 0.5, 0.16, 3.0, "tri"),
                     tone(bass[ci % 4], beat * 0.5, 0.10, 3.0, "square"))
            bs = np.concatenate([bs, bs])[:len(arp)]
            out.append(mix(arp, bs))
    sig = seq(out)
    sig = sig / (np.max(np.abs(sig)) + 1e-6) * 0.55
    return sig
write_wav(os.path.join("..", "bgm", "boss.wav"), boss_bgm())
print("bgm: 3")
print("DONE")
