#!/usr/bin/env python3
"""플레이어 외형 변형(머리색×옷색). player_0..player_N.png 생성. player_0 == 기본."""
import os
from PIL import Image, ImageDraw
ROOT=os.environ.get("LIFEGAME_ROOT","/home/user/LifeGame")
OUT=os.path.join(ROOT,"assets","sprites"); os.makedirs(OUT,exist_ok=True)
G=32; S=6
def C(h): h=h.lstrip("#"); return tuple(int(h[i:i+2],16) for i in (0,2,4))+(255,)

def draw_player(hair, cloth, brooch=C("ffd84d")):
    img=Image.new("RGBA",(G,G),(0,0,0,0)); d=ImageDraw.Draw(img,"RGBA")
    skin=(255,224,200,255)
    d.ellipse([8,4,24,20], fill=skin)             # 머리
    d.pieslice([8,3,24,18],180,360, fill=hair); d.rectangle([8,3,24,8], fill=hair)  # 앞머리
    d.ellipse([13,12,15,14], fill=(50,45,60,255)); d.ellipse([17,12,19,14], fill=(50,45,60,255))
    d.ellipse([11,14,13,16], fill=(255,150,170,200)); d.ellipse([19,14,21,16], fill=(255,150,170,200))
    d.arc([14,14,18,17],0,180, fill=(150,90,100,255))
    d.rectangle([10,20,22,30], fill=cloth)          # 몸
    d.polygon([(10,20),(22,20),(24,31),(8,31)], fill=cloth)
    d.ellipse([15,21,17,23], fill=brooch)
    return img.resize((G*S,G*S), Image.NEAREST)

# 0번은 기존 기본(갈색머리/보라옷)과 동일 — player.png도 갱신
PRESETS=[
    (C("8a5a3a"), C("c79bff")),  # 0 기본
    (C("3a2a44"), C("7fb3e0")),  # 1 흑발/하늘
    (C("d9a93a"), C("8ad17f")),  # 2 금발/연두
    (C("d96a6a"), C("ffd166")),  # 3 분홍머리/노랑
    (C("5a8a6a"), C("f08fb0")),  # 4 민트머리/분홍
    (C("6a5acf"), C("ffae6b")),  # 5 보라머리/주황
]
for i,(h,c) in enumerate(PRESETS):
    im=draw_player(h,c)
    im.save(os.path.join(OUT,"player_%d.png"%i))
draw_player(*PRESETS[0]).save(os.path.join(OUT,"player.png"))
print("player variants:", len(PRESETS))
