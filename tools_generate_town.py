#!/usr/bin/env python3
"""LifeGame 고퀄 마을 아트 생성기 (코지 RPG 풍).
- ground.png: 맵 전체 바닥을 한 장으로 합성(잔디 노이즈 + 광장 돌바닥 + 길 + 꽃/디테일)
- 건물/소품: 셰이딩·아웃라인·디테일 적용한 투명 PNG
출력: assets/town/
"""
import os, math, random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

random.seed(7); np.random.seed(7)
ROOT = os.environ.get("LIFEGAME_ROOT", "/home/user/LifeGame")
OUT = os.path.join(ROOT, "assets", "town")
os.makedirs(OUT, exist_ok=True)

MAP = 1600          # 맵 한 변(px)
OUT_SCALE = 1       # ground는 이미 큰 해상도

# ---------- 색 팔레트 ----------
INK = (62, 52, 64, 255)
def C(h):
    h = h.lstrip("#"); return tuple(int(h[i:i+2],16) for i in (0,2,4)) + (255,)

GRASS1 = C("88c860"); GRASS2 = C("7bbd53"); GRASS3 = C("9ad46f"); GRASS_DK = C("5fa844")
SOIL   = C("caa06a"); SOIL_DK = C("b48a54"); SOIL_ED = C("9c7644")
COBBLE = C("c9c2cf"); COBBLE2= C("b6aebe"); COBBLE_ED = C("8d8499")
WATER  = C("7fd0ee"); WATER_DK = C("57b6e0")

def shade(col, f):
    r,g,b,a = col
    return (max(0,min(255,int(r*f))), max(0,min(255,int(g*f))), max(0,min(255,int(b*f))), a)

# ====================================================================
#  바닥 합성 (numpy 노이즈 잔디 + PIL 디테일)
# ====================================================================
def value_noise(size, scale):
    g = np.random.rand(size//scale+2, size//scale+2)
    # 부드럽게 업스케일(쌍선형)
    img = Image.fromarray((g*255).astype("uint8")).resize((size,size), Image.BILINEAR)
    return np.asarray(img, dtype=float)/255.0

def build_ground():
    n = value_noise(MAP, 24)*0.6 + value_noise(MAP, 8)*0.4
    base = np.zeros((MAP, MAP, 4), dtype="uint8")
    g1 = np.array(GRASS1); g2 = np.array(GRASS3); gd = np.array(GRASS_DK)
    # 잔디 그라데이션(노이즈로 g1~g3 보간 + 어두운 얼룩)
    t = np.clip((n-0.3)/0.5, 0, 1)[...,None]
    col = (g1*(1-t) + g2*t).astype("uint8")
    dark = (value_noise(MAP, 6) < 0.28)[...,None]
    col = np.where(dark, (col.astype(float)*0.88).astype("uint8"), col)
    base[...,:3] = col[...,:3]; base[...,3] = 255
    img = Image.fromarray(base, "RGBA")
    d = ImageDraw.Draw(img, "RGBA")
    c = MAP//2

    # --- 길(흙) : 십자 + 광장으로 이어지게 ---
    road_w = 150
    def road(x0,y0,x1,y1,w):
        d.line([(x0,y0),(x1,y1)], fill=SOIL, width=w)
    road(c, 120, c, MAP-120, road_w)
    road(120, c, MAP-120, c, road_w)
    # 길 가장자리 어둡게 + 자갈
    for off in (-1,1):
        d.line([(c+off*road_w//2, 120),(c+off*road_w//2, MAP-120)], fill=SOIL_ED, width=6)
        d.line([(120, c+off*road_w//2),(MAP-120, c+off*road_w//2)], fill=SOIL_ED, width=6)
    # 길 자갈 디테일
    for _ in range(900):
        if random.random()<0.5:
            x = c + random.randint(-road_w//2+8, road_w//2-8); y = random.randint(140, MAP-140)
        else:
            y = c + random.randint(-road_w//2+8, road_w//2-8); x = random.randint(140, MAP-140)
        r = random.randint(2,4)
        d.ellipse([x-r,y-r,x+r,y+r], fill=random.choice([SOIL_DK, shade(SOIL,0.92)]))

    # --- 중앙 광장(원형 돌바닥) ---
    R = 300
    d.ellipse([c-R, c-R, c+R, c+R], fill=COBBLE)
    d.ellipse([c-R, c-R, c+R, c+R], outline=COBBLE_ED, width=8)
    # 돌 패턴(방사형 벽돌 느낌)
    for ring in range(40, R, 46):
        steps = max(8, int(ring/16))
        for s in range(steps):
            a = (s/steps)*2*math.pi + (ring*0.03)
            x = c + math.cos(a)*ring; y = c + math.sin(a)*ring
            d.ellipse([x-7,y-7,x+7,y+7], outline=COBBLE_ED, width=2)
        d.ellipse([c-ring, c-ring, c+ring, c+ring], outline=COBBLE2, width=2)

    # --- 꽃밭/디테일(광장 밖 잔디에) ---
    flowers = [C("ff8fb1"), C("ffd166"), C("f06aa8"), C("c79bff"), C("ffffff")]
    for _ in range(700):
        x = random.randint(20, MAP-20); y = random.randint(20, MAP-20)
        # 광장/길 위는 피함
        if math.hypot(x-c, y-c) < R+10: continue
        if abs(x-c) < road_w//2+8 or abs(y-c) < road_w//2+8: continue
        rnd = random.random()
        if rnd < 0.5:
            d.line([(x,y),(x, y-random.randint(3,6))], fill=GRASS_DK, width=2)  # 풀잎
        elif rnd < 0.8:
            col = random.choice(flowers)
            d.ellipse([x-2,y-2,x+2,y+2], fill=col)
            d.ellipse([x-1,y-1,x+1,y+1], fill=C("ffffff"))
        else:
            d.ellipse([x-1,y-1,x,y], fill=shade(GRASS3,1.08))
    # 가장자리 비네팅(살짝 어둡게)
    vg = Image.new("L", (MAP,MAP), 0); vd = ImageDraw.Draw(vg)
    vd.rectangle([0,0,MAP,MAP], outline=0)
    return img

build_ground().save(os.path.join(OUT, "ground.png"))
print("ground done")

# ====================================================================
#  건물 (셰이딩 + 아웃라인 + 디테일). 큰 논리 해상도 후 NEAREST 업스케일.
# ====================================================================
def newimg(w,h):
    return Image.new("RGBA",(w,h),(0,0,0,0))

def out_rect(d, box, fill, ow=2):
    d.rectangle(box, fill=fill)
    d.rectangle(box, outline=INK, width=ow)

def shadow(d, w, h):
    d.ellipse([w*0.12, h-12, w*0.88, h-1], fill=(0,0,0,55))

def roof_shingles(d, pts, base):
    # 삼각 지붕 + 기와 줄무늬
    d.polygon(pts, fill=base)
    d.polygon(pts, outline=INK)
    topx = pts[1][0]; topy=pts[1][1]; ly=pts[0][1]
    rows = int((ly-topy)/7)
    for i in range(1, rows):
        yy = topy + i*7
        # 폭 보간
        f = (yy-topy)/(ly-topy)
        x0 = pts[1][0] + (pts[0][0]-pts[1][0])*f
        x1 = pts[1][0] + (pts[2][0]-pts[1][0])*f
        d.line([(x0,yy),(x1,yy)], fill=shade(base,0.86), width=1)

def window(d, x, y, w=10, h=12, lit=True):
    out_rect(d, [x,y,x+w,y+h], (190,225,255,255), 2)
    if lit:
        d.rectangle([x+1,y+1,x+w-1,y+h//2], fill=(255,240,180,255))
    d.line([x+w//2,y,x+w//2,y+h], fill=INK)
    d.line([x,y+h//2,x+w,y+h//2], fill=INK)
    # 화분
    d.rectangle([x-1,y+h, x+w+1, y+h+3], fill=C("b4724a"))
    for fx in range(x, x+w, 3):
        d.ellipse([fx,y+h-1,fx+2,y+h+1], fill=random.choice([C("ff8fb1"),C("ffd166")]))

def door(d, x, y, w, h, col=C("8a5a37")):
    out_rect(d, [x,y,x+w,y+h], col, 2)
    d.line([x+w//2,y,x+w//2,y+h], fill=shade(col,0.8))
    d.ellipse([x+w-4,y+h//2-1,x+w-2,y+h//2+1], fill=C("ffd84d"))
    # 계단
    d.rectangle([x-2,y+h,x+w+2,y+h+3], fill=C("c9c2cf"))

def sign(d, cx, y, icon_col):
    d.line([(cx,y),(cx,y+6)], fill=INK, width=2)
    out_rect(d, [cx-9,y+6,cx+9,y+18], C("d8b483"), 2)
    d.ellipse([cx-4,y+9,cx+4,y+15], fill=icon_col)

def banner(d, x, y, col):
    d.line([(x,y),(x,y-14)], fill=C("9a7b5a"), width=2)
    d.polygon([(x,y-14),(x+14,y-11),(x,y-4)], fill=col)
    d.polygon([(x,y-14),(x+14,y-11),(x,y-4)], outline=INK)

def chimney(d, x, y, smoke=True):
    out_rect(d, [x,y,x+7,y+12], C("9c6b4a"), 2)
    if smoke:
        for i,(dx,dy,r) in enumerate([(3,-6,3),(6,-12,4),(9,-20,5)]):
            d.ellipse([x+dx-r, y+dy-r, x+dx+r, y+dy+r], fill=(245,245,245,150))

def cottage(wall, roof, flag, big=False, grand=False):
    W,H = (96,108) if big else (80,92)
    im = newimg(W,H); d=ImageDraw.Draw(im,"RGBA")
    shadow(d, W, H)
    wy = H-46 if not big else H-56
    # 벽 + 목조 골조
    out_rect(d, [10, wy, W-10, H-6], wall, 2)
    # 벽 음영(우측)
    d.rectangle([W-22, wy+2, W-12, H-8], fill=shade(wall,0.9))
    # 목조 프레임
    for fx in [10, W//2-1, W-12]:
        d.line([(fx,wy),(fx,H-6)], fill=C("8a6b4a"), width=2)
    d.line([(10,wy+ (H-wy)//2),(W-10, wy+(H-wy)//2)], fill=C("8a6b4a"), width=2)
    # 지붕(넓은 처마)
    roof_shingles(d, [(2,wy+4),(W//2, wy-30 if not grand else wy-44),(W-2,wy+4)], roof)
    chimney(d, W-28, wy-18)
    if grand:
        # 첨탑/돔(마을회관=영주성 느낌)
        d.rectangle([W//2-6, wy-44, W//2+6, wy-30], fill=shade(roof,0.9))
        d.polygon([(W//2-9,wy-44),(W//2,wy-66),(W//2+9,wy-44)], fill=C("f0c45a"))
        d.polygon([(W//2-9,wy-44),(W//2,wy-66),(W//2+9,wy-44)], outline=INK)
        d.ellipse([W//2-3, wy-72, W//2+3, wy-66], fill=C("ffe08a"))
    # 창 + 문
    door(d, W//2-7, H-26, 14, 20)
    window(d, 16, wy+8); window(d, W-28, wy+8)
    if flag: banner(d, W//2, wy-30 if not grand else wy-66, flag)
    sign(d, W//2, H-30, shade(roof,0.8))
    return im

def market_stall():
    W,H=92,96; im=newimg(W,H); d=ImageDraw.Draw(im,"RGBA")
    shadow(d,W,H)
    # 좌판 + 줄무늬 차양
    out_rect(d, [12,H-40,W-12,H-6], C("e9dcc0"),2)
    # 차양(줄무늬)
    ay=H-58
    for i in range(0,W-16,12):
        col = C("ff7a7a") if (i//12)%2==0 else C("fff0f0")
        d.polygon([(8+i,ay),(8+i+12,ay),(8+i+12,ay+10),(8+i+6,ay+16),(8+i,ay+10)], fill=col)
    d.rectangle([6,ay-3,W-6,ay+2], fill=C("9a7b5a"))
    d.line([(10,ay),(10,H-40)], fill=C("9a7b5a"), width=2)
    d.line([(W-10,ay),(W-10,H-40)], fill=C("9a7b5a"), width=2)
    # 진열 농산물
    goods=[C("ff6b6b"),C("ffd166"),C("8ad17f"),C("c79bff"),C("ffa94d")]
    for i in range(6):
        gx=18+i*11
        d.ellipse([gx,H-44,gx+8,H-36], fill=random.choice(goods))
    sign(d, W//2, H-44, C("8ad17f"))
    return im

def bulletin():
    W,H=56,72; im=newimg(W,H); d=ImageDraw.Draw(im,"RGBA")
    shadow(d,W,H)
    d.rectangle([12,H-30,16,H-6], fill=C("8a6b4a")); d.rectangle([W-16,H-30,W-12,H-6], fill=C("8a6b4a"))
    out_rect(d,[6,H-56,W-6,H-28], C("b9885c"),2)
    out_rect(d,[10,H-52,W-10,H-32], C("d8c4a0"),1)
    # 작은 종이쪽지
    for (x,y,c) in [(14,H-50,C("fffef0")),(28,H-49,C("fff3d6")),(20,H-42,C("eaf6ff")),(34,H-43,C("ffe9f0"))]:
        d.rectangle([x,y,x+10,y+8], fill=c); d.rectangle([x,y,x+10,y+8], outline=INK)
    # 작은 지붕
    d.polygon([(4,H-56),(W//2,H-66),(W-4,H-56)], fill=C("c77d52"))
    d.polygon([(4,H-56),(W//2,H-66),(W-4,H-56)], outline=INK)
    return im

def dungeon_gate():
    W,H=104,96; im=newimg(W,H); d=ImageDraw.Draw(im,"RGBA")
    shadow(d,W,H)
    rock=C("8b8597"); rock_d=C("6f697d")
    # 바위 언덕
    d.pieslice([4,8,W-4,H+30],180,360, fill=rock)
    d.rectangle([4,H//2,W-4,H-6], fill=rock)
    # 음영
    for _ in range(40):
        x=random.randint(8,W-8); y=random.randint(20,H-10)
        d.ellipse([x,y,x+random.randint(3,7),y+random.randint(2,5)], fill=rock_d)
    # 입구 아치(돌 테두리)
    ax0,ax1=W//2-26, W//2+26
    d.pieslice([ax0-6,H-58,ax1+6,H+18],180,360, fill=C("5a5468"))
    d.pieslice([ax0,H-50,ax1,H+10],180,360, fill=(28,20,38,255))
    d.rectangle([ax0,H-22,ax1,H-6], fill=(28,20,38,255))
    # 횃불 2개
    for tx in (ax0-12, ax1+10):
        d.rectangle([tx,H-40,tx+3,H-22], fill=C("6b4a30"))
        d.ellipse([tx-3,H-48,tx+6,H-38], fill=C("ffb24d"))
        d.ellipse([tx-1,H-46,tx+4,H-40], fill=C("ffe08a"))
    # 계단
    for i in range(3):
        d.rectangle([ax0+i*3, H-6+i*2, ax1-i*3, H-4+i*2], fill=shade(COBBLE,0.9-i*0.05))
    return im

buildings = {
    "guild":    cottage(C("efe0c6"), C("d96a5a"), C("ff7a7a")),         # 모험가 길드(여관풍)
    "training": cottage(C("dde6f2"), C("5d86c9"), C("6f9ae0")),         # 훈련소
    "library":  cottage(C("e7def4"), C("8a6cc9"), C("a98ce0"), big=True),# 도서관(큼)
    "hall":     cottage(C("f3ead0"), C("e0b85a"), C("f0c45a"), big=True, grand=True), # 마을회관(영주성 씨앗)
    "home":     cottage(C("fbe0ea"), C("f08fb0"), C("ff9ec0")),         # 우리집
    "market":   market_stall(),
    "board":    bulletin(),
    "dungeon":  dungeon_gate(),
}
SCALE = 3
for name, im in buildings.items():
    g = im.width
    im.resize((im.width*SCALE, im.height*SCALE), Image.NEAREST).save(os.path.join(OUT, name+".png"))
print("buildings done")

# ====================================================================
#  소품
# ====================================================================
def tree2():
    W,H=72,84; im=newimg(W,H); d=ImageDraw.Draw(im,"RGBA")
    shadow(d,W,H)
    d.rectangle([W//2-5,H-34,W//2+5,H-6], fill=C("9a6b46"))
    d.line([W//2,H-34,W//2,H-6], fill=shade(C("9a6b46"),0.8), width=2)
    for (cx,cy,r,c) in [(W//2,28,30,C("6fae53")),(W//2-14,34,20,C("7bbd5e")),(W//2+14,34,20,C("7bbd5e")),(W//2,20,22,C("8fd06f"))]:
        d.ellipse([cx-r,cy-r,cx+r,cy+r], fill=c)
    for _ in range(24):
        x=random.randint(12,W-12); y=random.randint(6,52)
        d.ellipse([x,y,x+2,y+2], fill=C("a3dd86"))
    return im

def lamp():
    W,H=24,64; im=newimg(W,H); d=ImageDraw.Draw(im,"RGBA")
    shadow(d,W,H)
    d.rectangle([W//2-2,12,W//2+2,H-6], fill=C("4a4a55"))
    out_rect(d,[W//2-7,2,W//2+7,14], C("3a3a44"),2)
    d.ellipse([W//2-5,4,W//2+5,12], fill=C("ffe08a"))
    d.ellipse([W//2-8,1,W//2+8,16], fill=(255,224,138,70))
    return im

def fence_h():
    W,H=64,22; im=newimg(W,H); d=ImageDraw.Draw(im,"RGBA")
    d.rectangle([0,8,W,12], fill=C("d8c4a0")); d.rectangle([0,8,W,12], outline=INK)
    for x in range(6,W,16):
        out_rect(d,[x,2,x+6,H-2], C("e6d4b0"),1)
    return im

def flowerbed():
    W,H=40,28; im=newimg(W,H); d=ImageDraw.Draw(im,"RGBA")
    out_rect(d,[2,H-14,W-2,H-2], C("a9743f"),2)
    cols=[C("ff8fb1"),C("ffd166"),C("c79bff"),C("ff6b6b")]
    for i in range(8):
        x=6+i*4; d.line([(x,H-14),(x,H-22)], fill=C("4f9d3f"), width=1)
        d.ellipse([x-2,H-26,x+2,H-22], fill=random.choice(cols))
    return im

def well():
    W,H=48,56; im=newimg(W,H); d=ImageDraw.Draw(im,"RGBA")
    shadow(d,W,H)
    out_rect(d,[8,H-26,W-8,H-4], C("b6aebe"),2)
    d.ellipse([12,H-30,W-12,H-20], fill=(40,60,80,255))
    d.rectangle([10,H-44,14,H-26], fill=C("8a6b4a")); d.rectangle([W-14,H-44,W-10,H-26], fill=C("8a6b4a"))
    d.polygon([(6,H-44),(W//2,H-56),(W-6,H-44)], fill=C("c77d52")); d.polygon([(6,H-44),(W//2,H-56),(W-6,H-44)], outline=INK)
    return im

def barrel():
    W,H=24,30; im=newimg(W,H); d=ImageDraw.Draw(im,"RGBA")
    shadow(d,W,H)
    out_rect(d,[4,6,W-4,H-4], C("9a6b46"),2)
    d.line([(4,12),(W-4,12)], fill=C("6b4a30"), width=2); d.line([(4,H-12),(W-4,H-12)], fill=C("6b4a30"), width=2)
    return im

def petal():
    im=newimg(10,10); d=ImageDraw.Draw(im,"RGBA")
    d.ellipse([2,1,8,9], fill=C("ffb3cf"))
    d.ellipse([3,2,6,6], fill=C("ffd6e6"))
    return im

def firefly():
    im=newimg(10,10); d=ImageDraw.Draw(im,"RGBA")
    d.ellipse([0,0,9,9], fill=(255,240,150,90))
    d.ellipse([3,3,6,6], fill=C("fff3a0"))
    return im

props = {"tree": tree2(), "lamp": lamp(), "fence": fence_h(), "flowerbed": flowerbed(),
		"well": well(), "barrel": barrel(), "petal": petal(), "firefly": firefly()}
for name, im in props.items():
    im.resize((im.width*SCALE, im.height*SCALE), Image.NEAREST).save(os.path.join(OUT, name+".png"))
print("props done")

# NPC 스프라이트(주민/상인) — 간단 큐트
def npc(hair, cloth):
    g=24; im=newimg(g,g); d=ImageDraw.Draw(im,"RGBA")
    d.ellipse([6,40-40+ -0+0,0,0]) if False else None
    d.ellipse([7,3,17,13], fill=C("ffe0c8"))
    d.pieslice([5,1,19,15],180,360, fill=hair); d.rectangle([5,1,19,6], fill=hair)
    d.ellipse([9,7,11,9], fill=INK); d.ellipse([13,7,15,9], fill=INK)
    d.ellipse([8,9,10,11], fill=(255,150,170,180)); d.ellipse([14,9,16,11], fill=(255,150,170,180))
    d.rectangle([8,14,16,22], fill=cloth); d.polygon([(8,14),(16,14),(18,23),(6,23)], fill=cloth)
    return im.resize((g*4,g*4), Image.NEAREST)
for i,(h,c) in enumerate([(C("5a3b2a"),C("7fb3e0")),(C("3a2a44"),C("e08fb0")),(C("c08a3a"),C("8ad17f")),(C("2a2a2a"),C("ffd166"))]):
    npc(h,c).save(os.path.join(OUT, "npc%d.png"%i))
print("npcs done")

# ---- 성장형 중앙 건물: 영주성 / 황궁 ----
def crenellate(d, x0, x1, y, col):
    x = x0
    while x < x1:
        d.rectangle([x, y-6, x+6, y], fill=col); d.rectangle([x,y-6,x+6,y], outline=INK)
        x += 12

def tower(d, x, y0, y1, w, stone, roofc, cone=True):
    out_rect(d, [x, y0, x+w, y1], stone, 2)
    d.rectangle([x+w-6, y0+2, x+w, y1-2], fill=shade(stone,0.9))
    crenellate(d, x, x+w, y0, shade(stone,0.92))
    if cone:
        d.polygon([(x-3,y0-2),(x+w//2,y0-26),(x+w+3,y0-2)], fill=roofc)
        d.polygon([(x-3,y0-2),(x+w//2,y0-26),(x+w+3,y0-2)], outline=INK)
        d.ellipse([x+w//2-2,y0-30,x+w//2+2,y0-26], fill=C("ffd84d"))
    # 화살 구멍
    d.rectangle([x+w//2-1, y0+8, x+w//2+1, y0+16], fill=INK)

def castle():
    W,H=132,138; im=newimg(W,H); d=ImageDraw.Draw(im,"RGBA")
    shadow(d,W,H)
    stone=C("c3c8d2"); roofc=C("5d86c9")
    # 성벽
    out_rect(d,[20,H-60,W-20,H-6], stone,2)
    crenellate(d, 20, W-20, H-60, shade(stone,0.92))
    # 좌우 탑
    tower(d, 6, H-98, H-6, 30, stone, roofc)
    tower(d, W-36, H-98, H-6, 30, stone, roofc)
    # 중앙 천수각
    tower(d, W//2-26, H-112, H-8, 52, stone, roofc)
    # 큰 지붕
    d.polygon([(W//2-30,H-110),(W//2,H-140),(W//2+30,H-110)], fill=roofc)
    d.polygon([(W//2-30,H-110),(W//2,H-140),(W//2+30,H-110)], outline=INK)
    banner(d, W//2, H-140, C("ff7a7a"))
    # 성문
    d.rounded_rectangle([W//2-13,H-44,W//2+13,H-6], radius=12, fill=C("6b4a30"))
    d.rounded_rectangle([W//2-13,H-44,W//2+13,H-6], radius=12, outline=INK)
    for gx in range(W//2-13, W//2+13, 6): d.line([(gx,H-44),(gx,H-6)], fill=shade(C("6b4a30"),0.8))
    # 창
    for wx in (34, W-46): window(d, wx, H-52)
    return im

def palace():
    W,H=152,150; im=newimg(W,H); d=ImageDraw.Draw(im,"RGBA")
    shadow(d,W,H)
    wall=C("f6eede"); gold=C("f0c45a"); gold_d=C("d6a63e")
    # 넓은 기단(계단)
    for i in range(4):
        d.rectangle([10+i*4, H-14+i*2, W-10-i*4, H-10+i*2], fill=shade(COBBLE,0.95-i*0.04))
    # 본관
    out_rect(d,[18,H-66,W-18,H-12], wall,2)
    # 기둥
    for cx in range(28, W-24, 18):
        d.rectangle([cx,H-66,cx+6,H-14], fill=shade(wall,0.9)); d.rectangle([cx,H-66,cx+6,H-14], outline=shade(wall,0.8))
    # 황금 양파 돔 3개
    def dome(cx, base_y, r):
        d.rectangle([cx-r,base_y-4,cx+r,base_y+4], fill=gold_d)
        d.pieslice([cx-r,base_y-2*r,cx+r,base_y+2], 180,360, fill=gold)
        d.polygon([(cx,base_y-2*r-10),(cx-3,base_y-2*r+2),(cx+3,base_y-2*r+2)], fill=gold)
        d.ellipse([cx-2,base_y-2*r-14,cx+2,base_y-2*r-10], fill=C("fff0b0"))
        d.pieslice([cx-r,base_y-2*r,cx+r,base_y+2], 180,360, outline=INK)
    dome(W//2, H-66, 22)
    dome(W//2-44, H-60, 14)
    dome(W//2+44, H-60, 14)
    # 대문
    d.rounded_rectangle([W//2-16,H-54,W//2+16,H-12], radius=14, fill=gold_d)
    d.rounded_rectangle([W//2-13,H-50,W//2+13,H-12], radius=12, fill=C("7a5a90"))
    banner(d, W//2-30, H-66, C("c79bff")); banner(d, W//2+30, H-66, C("c79bff"))
    return im

# ---- 펫 ----
def pet_base(body):
    g=20; im=newimg(g,g); d=ImageDraw.Draw(im,"RGBA")
    d.ellipse([3,18,17,20], fill=(0,0,0,40))
    return im, d, g

def pet_cat():
    im,d,g=pet_base(None); c=C("ffcf8f")
    d.polygon([(5,8),(7,2),(10,8)], fill=c); d.polygon([(15,8),(13,2),(10,8)], fill=c)
    d.ellipse([4,6,16,18], fill=c)
    d.ellipse([7,10,9,12], fill=INK); d.ellipse([11,10,13,12], fill=INK)
    d.ellipse([6,12,8,14], fill=(255,150,170,180)); d.ellipse([12,12,14,14], fill=(255,150,170,180))
    d.arc([8,12,12,15],0,180, fill=INK)
    d.line([(16,14),(19,10)], fill=c, width=2)
    return im
def pet_dog():
    im,d,g=pet_base(None); c=C("c89a6a")
    d.ellipse([4,6,16,18], fill=c)
    d.ellipse([2,5,7,13], fill=shade(c,0.85)); d.ellipse([13,5,18,13], fill=shade(c,0.85))
    d.ellipse([7,10,9,12], fill=INK); d.ellipse([11,10,13,12], fill=INK)
    d.ellipse([9,12,11,14], fill=INK)
    return im
def pet_slime():
    im,d,g=pet_base(None); c=C("8fe3c8")
    d.pieslice([3,4,17,20],180,360, fill=c); d.rectangle([3,12,17,18], fill=c)
    d.ellipse([7,9,9,12], fill=INK); d.ellipse([11,9,13,12], fill=INK)
    d.ellipse([8,8,9,9], fill=(255,255,255,220))
    d.arc([8,11,12,14],0,180, fill=INK)
    return im
def pet_bird():
    im,d,g=pet_base(None); c=C("a9c8ff")
    d.ellipse([5,6,15,17], fill=c)
    d.polygon([(15,10),(19,11),(15,13)], fill=C("ffd166"))
    d.ellipse([8,9,10,11], fill=INK)
    d.polygon([(5,10),(1,12),(5,14)], fill=shade(c,0.85))
    return im
for nm, fn in {"pet_cat":pet_cat,"pet_dog":pet_dog,"pet_slime":pet_slime,"pet_bird":pet_bird}.items():
    fn().resize((20*4,20*4), Image.NEAREST).save(os.path.join(OUT, nm+".png"))
print("pets done")

castle().resize((132*SCALE,138*SCALE), Image.NEAREST).save(os.path.join(OUT, "castle.png"))
palace().resize((152*SCALE,150*SCALE), Image.NEAREST).save(os.path.join(OUT, "palace.png"))
print("castle/palace done")
print("DONE")
