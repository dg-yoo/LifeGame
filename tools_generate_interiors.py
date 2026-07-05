#!/usr/bin/env python3
"""시설 내부(인테리어) 배너 — 각 탭 상단에 표시. 가로로 넓은 귀여운 실내 장면."""
import os, random
from PIL import Image, ImageDraw
random.seed(11)
ROOT=os.environ.get("LIFEGAME_ROOT","/home/user/LifeGame")
OUT=os.path.join(ROOT,"assets","interiors"); os.makedirs(OUT,exist_ok=True)
INK=(62,52,64,255)
def C(h): h=h.lstrip("#"); return tuple(int(h[i:i+2],16) for i in (0,2,4))+(255,)
def shade(c,f): r,g,b,a=c; return (int(r*f),int(g*f),int(b*f),a)
W,H=160,76
def base(wall, floor):
    im=Image.new("RGBA",(W,H),(0,0,0,0)); d=ImageDraw.Draw(im,"RGBA")
    d.rectangle([0,0,W,H-20], fill=wall)
    d.rectangle([0,H-20,W,H], fill=floor)
    d.line([0,H-20,W,H-20], fill=shade(floor,0.8), width=2)
    # 바닥 판자
    for x in range(0,W,16): d.line([(x,H-20),(x,H)], fill=shade(floor,0.9))
    # 벽 액자/창
    d.rectangle([10,8,30,24], fill=C("bfe8ff")); d.rectangle([10,8,30,24], outline=INK)
    return im,d
def keeper(d,x, hair, cloth):
    d.ellipse([x,28,x+12,40], fill=C("ffe0c8")); d.pieslice([x-1,26,x+13,42],180,360, fill=hair); d.rectangle([x-1,26,x+13,31],fill=hair)
    d.ellipse([x+3,32,x+5,34], fill=INK); d.ellipse([x+7,32,x+9,34], fill=INK)
    d.ellipse([x+2,34,x+4,36], fill=(255,150,170,150)); d.ellipse([x+8,34,x+10,36], fill=(255,150,170,150))
    d.rectangle([x+1,40,x+11,52], fill=cloth); d.polygon([(x+1,40),(x+11,40),(x+13,53),(x-1,53)], fill=cloth)

def shop():
    im,d=base(C("f3e3c8"), C("c89a6a"))
    # 선반 + 상품
    d.rectangle([90,14,150,20], fill=C("a9743f")); d.rectangle([90,30,150,36], fill=C("a9743f"))
    goods=[C("ff6b6b"),C("ffd166"),C("8ad17f"),C("c79bff"),C("7fb3e0")]
    for i in range(6):
        d.ellipse([94+i*9,8,100+i*9,14], fill=random.choice(goods))
        d.rectangle([94+i*9,24,100+i*9,30], fill=random.choice(goods))
    # 계산대 + 점원
    d.rectangle([20,44,70,H-20], fill=C("b9885c")); d.rectangle([20,44,70,46], fill=C("d8b483"))
    keeper(d, 38, C("5a3b2a"), C("8ad17f"))
    return im
def forge():
    im,d=base(C("d9cfc0"), C("9a8c78"))
    # 화로
    d.rectangle([96,30,140,H-20], fill=C("5a5260")); d.ellipse([104,34,132,52], fill=C("ff7a3c")); d.ellipse([110,38,126,48], fill=C("ffd166"))
    # 모루
    d.polygon([(40,46),(64,46),(60,52),(44,52)], fill=C("6b6478")); d.rectangle([48,52,56,56], fill=C("6b6478"))
    keeper(d, 20, C("3a2a1a"), C("d96a5a"))
    # 망치 아이콘
    d.rectangle([30,30,33,42], fill=C("8a6b4a")); d.rectangle([26,28,37,33], fill=C("9aa0ad"))
    return im
def guildhall():
    im,d=base(C("efe0c6"), C("a9743f"))
    # 게시판 + 무기 거치
    d.rectangle([96,12,148,40], fill=C("b9885c")); d.rectangle([100,16,144,36], fill=C("d8c4a0"))
    for (x,y,c) in [(104,20,C("fffef0")),(118,19,C("fff3d6")),(110,28,C("eaf6ff"))]:
        d.rectangle([x,y,x+10,y+8], fill=c); d.rectangle([x,y,x+10,y+8], outline=INK)
    d.line([(30,12),(30,44)], fill=C("9aa0ad"), width=3)  # 검 거치
    d.polygon([(27,12),(33,12),(30,6)], fill=C("c0c6d2"))
    keeper(d, 50, C("c08a3a"), C("d96a5a"))
    return im
def library():
    im,d=base(C("e7def4"), C("9a8aa8"))
    for sx in (92,116,140):
        d.rectangle([sx,8,sx+18,H-20], fill=C("8a6b4a"))
        for by in range(10,H-22,8):
            for bx in range(0,18,4):
                d.rectangle([sx+bx,by,sx+bx+3,by+7], fill=random.choice([C("ff8fb1"),C("7fb3e0"),C("8ad17f"),C("ffd166"),C("c79bff")]))
    keeper(d, 30, C("3a2a44"), C("8a6cc9"))
    return im
def home():
    im,d=base(C("fbe0ea"), C("c89a6a"))
    # 침대 + 화분 + 액자
    d.rectangle([96,40,148,H-20], fill=C("f0a8c0")); d.rectangle([96,36,116,44], fill=C("fff0f5"))
    d.rectangle([40,44,54,H-20], fill=C("a9743f")); d.ellipse([38,38,56,48], fill=C("8fd06f"))
    keeper(d, 16, C("5a3b2a"), C("f08fb0"))
    return im

scenes={"shop":shop,"forge":forge,"guild":guildhall,"library":library,"home":home}
for nm,fn in scenes.items():
    fn().resize((W*4,H*4), Image.NEAREST).save(os.path.join(OUT,nm+".png"))
print("interiors done", list(scenes.keys()))
