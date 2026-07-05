#!/usr/bin/env python3
# 몬스터 스프라이트 재생성 — 아키타입별로 실루엣을 확실히 다르게(코지 파스텔 유지, 고퀄)
import os, json, colorsys, hashlib
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.environ.get("LIFEGAME_ROOT", "/home/user/LifeGame")
SPR = os.path.join(ROOT, "assets", "sprites")
G, SCALE = 32, 6

def hsv(h, s, v, a=255):
    r, g, b = colorsys.hsv_to_rgb((h % 360)/360.0, s, v)
    return (int(r*255), int(g*255), int(b*255), a)
def disc(d, cx, cy, r, c): d.ellipse([cx-r, cy-r, cx+r, cy+r], fill=c)
def px(d, x, y, c): d.rectangle([x, y, x, y], fill=c)
INK = (54, 46, 60, 255)

# 몬스터 → (아키타입, hue)
ARCH = {
 "slime":("slime",120),"named_kingslime":("slime",135),
 "rat":("quad",28),"wolf":("quad",215),"fox":("quad",26),"ice_wolf":("quad",195),"boar":("quad",18),
 "skeleton":("skeleton",46),"named_lich":("lich",278),
 "wraith":("ghost",272),
 "spider":("bug",320),"named_spider_matron":("bug",315),"scorpion":("bug",8),
 "bat":("bat",262),"bee":("bee",48),
 "harpy":("bird",298),"boss_phoenix":("phoenix",16),
 "mushroom":("mushroom",0),"treant":("tree",120),
 "golem":("golem",28),"crystal_golem":("golem",190),
 "goblin":("humanoid",95),"orc":("humanoid",100),"named_orclord":("humanoid",100),
 "imp":("humanoid",2),"lava_imp":("humanoid",12),"ghoul":("humanoid",160),
 "troll":("humanoid",150),"yeti":("humanoid",195),"named_frost_giant":("humanoid",200),
 "boss_minotaur":("humanoid",8),"boss_demon_knight":("humanoid",350),
 "raid_titan":("humanoid",45),"raid_god":("humanoid",50),"raid_demon":("demon",355),
 "chimera":("drake",22),"named_chimera_queen":("drake",330),"manticore":("drake",25),
 "boss_wyvern":("drake",205),"raid_dragon":("drake",5),
 "boss_kraken":("kraken",180),
}
def info(mid):
    if mid in ARCH: return ARCH[mid]
    h = int(hashlib.md5(mid.encode()).hexdigest(),16)
    return ("humanoid", h % 360)

def pal(hue):
    return (hsv(hue,0.50,0.95), hsv(hue,0.62,0.66), hsv(hue,0.28,1.0))  # body, dark, light

def eyes(d, lx, rx, ey, big=False, evil=False, glow=None):
    r = 3 if big else 2
    for ex in (lx, rx):
        if glow:
            disc(d, ex, ey, r+1, glow)
        disc(d, ex, ey, r, INK)
        px(d, ex-1, ey-1, (255,255,255,235))
    if evil:  # 화난 눈썹
        d.line([lx-2, ey-r-1, lx+2, ey-1], fill=INK, width=1)
        d.line([rx-2, ey-1, rx+2, ey-r-1], fill=INK, width=1)
def cheeks(d, lx, rx, cy):
    disc(d, lx, cy, 1, (255,150,170,170)); disc(d, rx, cy, 1, (255,150,170,170))
def smile(d, x0, x1, y, evil=False):
    if evil: d.line([x0, y, x1, y], fill=INK, width=1)
    else: d.arc([x0, y-2, x1, y+2], 0, 180, fill=INK)

# ---------- 아키타입 ----------
def a_slime(d, hue, big, crown=False):
    b,dk,lt = pal(hue)
    d.pieslice([4,7,28,33],180,360,fill=b); d.rectangle([4,20,28,28],fill=b)
    d.pieslice([4,7,28,33],180,360,outline=dk);
    disc(d,16,23,4,lt)
    eyes(d,12,20,18,big); cheeks(d,10,22,21); smile(d,14,18,22)
    if crown:
        cc=hsv(48,0.95,1.0); d.polygon([(10,7),(11,3),(14,6),(16,2),(18,6),(21,3),(22,7)],fill=cc); d.polygon([(10,7),(22,7)],outline=hsv(40,0.9,0.7))

def a_quad(d, hue, big, **k):
    b,dk,lt = pal(hue)
    # 다리 4개
    for lx in (8,12,19,23): d.rectangle([lx,22,lx+2,28],fill=dk)
    # 몸통(가로 타원)
    d.ellipse([6,14,26,25],fill=b)
    # 꼬리
    d.line([(25,18),(30,13)],fill=b,width=3)
    # 머리
    disc(d,10,13,6,b)
    # 귀(뾰족)
    d.polygon([(6,9),(7,3),(11,9)],fill=b); d.polygon([(11,9),(12,3),(15,9)],fill=b)
    d.polygon([(7,8),(8,5),(10,8)],fill=dk)
    # 주둥이
    d.ellipse([4,13,9,18],fill=lt); px(d,5,15,INK)
    eyes(d,9,13,12,big,evil=big); cheeks(d,8,14,15)
    if big: # 송곳니
        px(d,6,17,(255,255,255,255)); px(d,8,17,(255,255,255,255))

def a_humanoid(d, hue, big, horns=True, **k):
    b,dk,lt = pal(hue)
    # 다리
    d.rectangle([11,24,14,30],fill=dk); d.rectangle([18,24,21,30],fill=dk)
    # 몸통
    d.rectangle([9,16,23,25],fill=b); d.polygon([(9,16),(23,16),(24,25),(8,25)],fill=b)
    # 팔
    d.rectangle([5,17,9,24],fill=b); d.rectangle([23,17,27,24],fill=b)
    px(d,6,24,lt); px(d,26,24,lt)
    # 머리
    disc(d,16,11,7,b)
    if horns:
        d.polygon([(9,8),(7,2),(12,7)],fill=dk); d.polygon([(23,8),(25,2),(20,7)],fill=dk)
    eyes(d,13,19,11,big,evil=big); cheeks(d,11,21,13); smile(d,14,18,14,evil=big)
    if big: px(d,14,15,(255,255,255,255)); px(d,18,15,(255,255,255,255))  # 엄니

def a_bird(d, hue, big, **k):
    b,dk,lt = pal(hue)
    # 날개 크게
    d.polygon([(13,14),(1,6),(4,20),(13,20)],fill=dk)
    d.polygon([(19,14),(31,6),(28,20),(19,20)],fill=dk)
    d.polygon([(13,14),(3,9),(6,19)],fill=b)
    d.polygon([(19,14),(29,9),(26,19)],fill=b)
    # 몸통
    d.ellipse([11,12,21,26],fill=b); disc(d,16,16,3,lt)
    # 머리
    disc(d,16,9,5,b)
    # 부리
    d.polygon([(16,11),(20,13),(16,15)],fill=hsv(40,0.9,1.0))
    eyes(d,14,18,9,big);
    # 다리
    d.line([(14,26),(14,30)],fill=hsv(40,0.8,0.9)); d.line([(18,26),(18,30)],fill=hsv(40,0.8,0.9))

def a_bat(d, hue, big, **k):
    b,dk,lt = pal(hue)
    d.polygon([(13,12),(0,4),(2,16),(6,12),(9,17),(13,13)],fill=b)
    d.polygon([(19,12),(32,4),(30,16),(26,12),(23,17),(19,13)],fill=b)
    d.polygon([(13,12),(2,7),(5,14)],fill=dk); d.polygon([(19,12),(30,7),(27,14)],fill=dk)
    disc(d,16,14,6,b)
    d.polygon([(11,9),(12,4),(15,10)],fill=b); d.polygon([(21,9),(20,4),(17,10)],fill=b)
    eyes(d,13,19,13,big); cheeks(d,12,20,16);
    px(d,15,17,(255,255,255,255)); px(d,17,17,(255,255,255,255))

def a_bee(d, hue, big, **k):
    b,dk,lt = pal(hue)
    # 투명 날개
    d.ellipse([3,7,13,15],fill=(255,255,255,150)); d.ellipse([19,7,29,15],fill=(255,255,255,150))
    # 줄무늬 몸
    d.ellipse([9,11,23,27],fill=b)
    for yy in (14,18,22): d.rectangle([9,yy,23,yy+2],fill=dk)
    disc(d,16,10,4,b)
    # 더듬이
    d.line([(13,7),(11,3)],fill=INK); d.line([(19,7),(21,3)],fill=INK); px(d,11,3,INK); px(d,21,3,INK)
    eyes(d,14,18,10,big); smile(d,14,18,12)

def a_bug(d, hue, big, **k):
    b,dk,lt = pal(hue)
    # 다리 여러개
    for sy in (14,18,22):
        d.line([(10,sy),(2,sy-3)],fill=dk); d.line([(22,sy),(30,sy-3)],fill=dk)
    # 배(큰 원)
    disc(d,18,20,8,b); disc(d,18,20,4,lt)
    # 머리(작은 원)
    disc(d,10,15,5,b)
    eyes(d,8,12,14,big,glow=hsv(hue,0.8,1.0) if big else None);
    px(d,8,17,(255,255,255,255)); px(d,12,17,(255,255,255,255))  # 턱
    if big: # 집게(전갈/매트론)
        d.line([(6,15),(1,11)],fill=dk,width=2); d.line([(14,15),(19,11)],fill=dk,width=2)

def a_skeleton(d, hue, big, **k):
    bone=(236,234,220,255); sh=(180,178,165,255)
    # 갈비/몸
    d.rectangle([12,18,20,28],fill=bone)
    for yy in (20,23,26): d.line([12,yy,20,yy],fill=sh)
    d.rectangle([8,18,12,21],fill=bone); d.rectangle([20,18,24,21],fill=bone) # 팔
    # 두개골
    disc(d,16,12,7,bone); d.rectangle([12,15,20,19],fill=bone)
    disc(d,13,12,2,(30,30,40,255)); disc(d,19,12,2,(30,30,40,255))
    for x in range(13,20,2): d.line([x,15,x,19],fill=sh)

def a_lich(d, hue, big, **k):
    b,dk,lt = pal(hue)
    # 로브
    d.polygon([(8,30),(11,14),(21,14),(24,30)],fill=b)
    d.polygon([(8,30),(11,14),(21,14),(24,30)],outline=dk)
    # 후드 안 해골
    disc(d,16,12,6,(225,223,210,255))
    disc(d,13,12,2,hsv(hue,0.9,1.0)); disc(d,19,12,2,hsv(hue,0.9,1.0))  # 빛나는 눈
    # 후드
    d.polygon([(8,14),(16,2),(24,14)],fill=dk)
    d.arc([8,4,24,20],200,340,fill=b)
    # 지팡이
    d.line([(24,8),(24,28)],fill=hsv(30,0.6,0.6),width=1); disc(d,24,7,2,hsv(hue,0.9,1.0))

def a_ghost(d, hue, big, **k):
    b,dk,lt = pal(hue)
    bb = hsv(hue,0.35,0.98,235)
    d.pieslice([6,6,26,28],180,360,fill=bb); d.rectangle([6,17,26,28],fill=bb)
    for i,x in enumerate(range(6,25,5)): d.polygon([(x,28),(x+2,32),(x+4,28)],fill=bb)
    eyes(d,12,20,15,big,evil=True);
    d.ellipse([14,19,18,23],outline=INK)  # 입(놀란)

def a_mushroom(d, hue, big, **k):
    b,dk,lt = pal(hue); stalk=(245,240,225,255)
    d.rectangle([12,18,20,29],fill=stalk); d.ellipse([11,26,21,31],fill=stalk)
    d.pieslice([4,6,28,26],180,360,fill=b)
    for (sx,sy) in [(10,11),(20,12),(16,9),(8,16),(23,16)]: disc(d,sx,sy,2,(255,255,255,230))
    eyes(d,13,19,20,big); cheeks(d,11,21,22); smile(d,14,18,23)

def a_tree(d, hue, big, **k):
    b,dk,lt = pal(hue); bark=(120,84,58,255)
    d.rectangle([12,16,20,30],fill=bark); d.line([16,18,16,29],fill=(90,62,42,255))
    d.line([(12,20),(6,15)],fill=bark,width=2); d.line([(20,20),(26,15)],fill=bark,width=2)  # 가지팔
    disc(d,16,10,9,b); disc(d,9,13,5,b); disc(d,23,13,5,b)
    disc(d,13,9,2,lt); disc(d,20,11,2,lt)
    eyes(d,13,19,18,big); smile(d,14,18,21)

def a_golem(d, hue, big, **k):
    b,dk,lt = pal(hue)
    d.rectangle([8,22,13,30],fill=dk); d.rectangle([19,22,24,30],fill=dk)  # 다리
    d.rectangle([7,12,25,24],fill=b)  # 몸(각진 바위)
    d.rectangle([2,14,7,22],fill=b); d.rectangle([25,14,30,22],fill=b)  # 팔
    # 바위 균열
    d.line([(12,12),(14,18),(11,24)],fill=dk); d.line([(20,13),(18,20)],fill=dk)
    disc(d,11,9,2,b); disc(d,21,9,2,b)
    eyes(d,12,20,17,big,glow=hsv(hue,0.7,1.0) if big else None); smile(d,14,18,20)

def a_drake(d, hue, big, **k):
    b,dk,lt = pal(hue)
    # 날개
    d.polygon([(12,12),(1,4),(3,20),(12,18)],fill=dk); d.polygon([(20,12),(31,4),(29,20),(20,18)],fill=dk)
    d.polygon([(12,12),(4,8),(6,17)],fill=b); d.polygon([(20,12),(28,8),(26,17)],fill=b)
    # 몸 + 긴 목
    d.ellipse([10,16,22,28],fill=b)
    d.polygon([(15,18),(13,8),(18,6),(20,12)],fill=b)  # 목
    # 머리
    disc(d,17,7,4,b)
    d.polygon([(13,6),(11,1),(15,5)],fill=dk); d.polygon([(21,6),(23,1),(19,5)],fill=dk)  # 뿔
    d.polygon([(17,8),(22,9),(17,11)],fill=lt)  # 주둥이
    # 등 가시
    for yy in (16,20,24): d.polygon([(10,yy),(7,yy+2),(10,yy+3)],fill=dk)
    eyes(d,15,19,7,big,evil=True,glow=hsv(hue,0.9,1.0) if big else None)
    px(d,17,10,(255,255,255,255))  # 송곳니

def a_kraken(d, hue, big, **k):
    b,dk,lt = pal(hue)
    # 머리(둥근 종)
    d.pieslice([6,2,26,22],180,360,fill=b); d.rectangle([6,12,26,18],fill=b)
    disc(d,16,8,4,lt)
    # 촉수 여러개
    for i,bx in enumerate(range(7,26,4)):
        sway = 3 if i%2==0 else -3
        d.line([(bx,18),(bx+sway,24),(bx-sway,30)],fill=b if i%2==0 else dk,width=2)
    eyes(d,12,20,9,big,evil=big); cheeks(d,10,22,12); smile(d,14,18,13)

def a_phoenix(d, hue, big, **k):
    b,dk,lt = pal(hue); flame=hsv(hue+8,0.85,1.0)
    # 불꽃 날개
    d.polygon([(13,12),(0,2),(3,12),(2,22),(13,18)],fill=flame)
    d.polygon([(19,12),(32,2),(29,12),(30,22),(19,18)],fill=flame)
    d.polygon([(13,12),(4,6),(6,16)],fill=b); d.polygon([(19,12),(28,6),(26,16)],fill=b)
    d.ellipse([11,12,21,26],fill=b);
    # 머리깃
    disc(d,16,9,5,b); d.polygon([(14,5),(16,0),(18,5)],fill=flame)
    d.polygon([(16,11),(21,13),(16,15)],fill=hsv(40,0.9,1.0))  # 부리
    # 꼬리불꽃
    d.polygon([(13,26),(11,32),(16,28),(21,32),(19,26)],fill=flame)
    eyes(d,14,18,9,big,glow=flame)

DISPATCH = {"slime":a_slime,"quad":a_quad,"humanoid":a_humanoid,"bird":a_bird,"bat":a_bat,
 "bee":a_bee,"bug":a_bug,"skeleton":a_skeleton,"lich":a_lich,"ghost":a_ghost,"mushroom":a_mushroom,
 "tree":a_tree,"golem":a_golem,"drake":a_drake,"kraken":a_kraken,"phoenix":a_phoenix,"demon":a_humanoid}

def draw(mid):
    arch, hue = info(mid)
    big = mid.startswith("boss_") or mid.startswith("raid_") or mid.startswith("named_")
    im = Image.new("RGBA",(G,G),(0,0,0,0)); d = ImageDraw.Draw(im)
    # 그림자
    d.ellipse([7,28,25,31],fill=(0,0,0,45))
    kw = {}
    if arch=="slime" and "kingslime" in mid: kw["crown"]=True
    if arch=="demon": kw["horns"]=True
    DISPATCH[arch](d, hue, big, **kw)
    # 보스/레이드: 위압감 — 외곽 글로우 + 살짝 확대
    if big:
        glow = Image.new("RGBA",(G,G),(0,0,0,0)); gd=ImageDraw.Draw(glow)
        gd.ellipse([3,3,29,30],outline=hsv(hue,0.85,1.0,150),width=1)
        glow = glow.filter(ImageFilter.GaussianBlur(1.2))
        im = Image.alpha_composite(glow, im)
        im = im.resize((int(G*1.12),int(G*1.12)),Image.NEAREST)
        canvas=Image.new("RGBA",(G,G),(0,0,0,0))
        canvas.alpha_composite(im,(-(im.width-G)//2,-(im.height-G)))
        im=canvas
    return im.resize((G*SCALE,G*SCALE),Image.NEAREST)

if __name__=="__main__":
    ids=[m["id"] for m in json.load(open(os.path.join(ROOT,"data","monsters.json")))["monsters"]]
    for mid in ids:
        draw(mid).save(os.path.join(SPR,mid+".png"))
    print("monsters regenerated:", len(ids))
