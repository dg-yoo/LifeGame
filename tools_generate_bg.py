#!/usr/bin/env python3
"""전투 배경 3종(초원/동굴/던전) 생성. 가로로 넓은 스테이지."""
import os, random, math
import numpy as np
from PIL import Image, ImageDraw
random.seed(3)
ROOT=os.environ.get("LIFEGAME_ROOT","/home/user/LifeGame")
OUT=os.path.join(ROOT,"assets","sprites"); os.makedirs(OUT,exist_ok=True)
W,H=240,120
def C(h):
    h=h.lstrip("#"); return tuple(int(h[i:i+2],16) for i in (0,2,4))+(255,)
def grad(top,bot):
    im=Image.new("RGBA",(W,H))
    a=np.array(top,float); b=np.array(bot,float)
    arr=np.zeros((H,W,4),"uint8")
    for y in range(H):
        t=y/H; arr[y,:]= (a*(1-t)+b*t).astype("uint8")
    return Image.fromarray(arr,"RGBA")

def meadow():
    im=grad(C("bfe8ff"),C("e9f8d8")); d=ImageDraw.Draw(im,"RGBA")
    # 먼 언덕
    d.ellipse([-40,60,120,160], fill=C("a9dd92")); d.ellipse([120,70,300,180], fill=C("9ad486"))
    # 구름
    for (x,y,r) in [(40,22,12),(180,30,14),(110,16,10)]:
        d.ellipse([x-r,y-r,x+r,y+r], fill=(255,255,255,210)); d.ellipse([x,y-r+2,x+r+8,y+r], fill=(255,255,255,210))
    # 땅
    d.rectangle([0,H-30,W,H], fill=C("8fce6e"))
    d.line([0,H-30,W,H-30], fill=C("79bd57"), width=3)
    for _ in range(40):
        x=random.randint(0,W); y=random.randint(H-28,H-4); d.line([(x,y),(x,y-4)], fill=C("6fae53"))
    return im

def cave():
    im=grad(C("3a3550"),C("23202f")); d=ImageDraw.Draw(im,"RGBA")
    for _ in range(10):  # 종유석
        x=random.randint(10,W-10); h=random.randint(10,28)
        d.polygon([(x-6,0),(x+6,0),(x,h)], fill=C("4a4560"))
    d.rectangle([0,H-28,W,H], fill=C("4a4458"))
    d.line([0,H-28,W,H-28], fill=C("5e5870"), width=3)
    for _ in range(20):
        x=random.randint(0,W); y=random.randint(H-26,H-6); d.ellipse([x,y,x+random.randint(3,7),y+3], fill=C("3a3548"))
    # 푸른 결정
    for (x,y) in [(30,H-40),(200,H-44)]:
        d.polygon([(x,y),(x-4,y+10),(x+4,y+10)], fill=(120,200,240,200))
    return im

def dungeon():
    im=grad(C("5a5266"),C("433c52")); d=ImageDraw.Draw(im,"RGBA")
    # 벽돌
    for yy in range(0,H-28,14):
        off=(yy//14)%2*14
        for xx in range(-off,W,28):
            d.rectangle([xx,yy,xx+26,yy+12], outline=C("4a4358"), width=1)
    d.rectangle([0,H-28,W,H], fill=C("6b6478"))
    d.line([0,H-28,W,H-28], fill=C("847d96"), width=3)
    # 횃불
    for x in (24,W-24):
        d.rectangle([x-1,40,x+1,54], fill=C("6b4a30"))
        d.ellipse([x-5,30,x+5,44], fill=(255,180,80,210)); d.ellipse([x-2,32,x+3,42], fill=(255,230,140,230))
    return im

def snow():
    im=grad(C("cfe6f5"),C("eef6fb")); d=ImageDraw.Draw(im,"RGBA")
    d.ellipse([-40,64,120,170], fill=C("dbe9f2")); d.ellipse([120,74,300,190], fill=C("e8f2f8"))
    for (x,y,r) in [(40,22,12),(180,30,14)]:
        d.ellipse([x-r,y-r,x+r,y+r], fill=(255,255,255,210))
    d.rectangle([0,H-30,W,H], fill=C("f2f8fc")); d.line([0,H-30,W,H-30], fill=C("cfe0ec"), width=3)
    for _ in range(50):
        x=random.randint(0,W); y=random.randint(0,H); d.ellipse([x,y,x+2,y+2], fill=(255,255,255,200))
    for sx in (24,200):
        d.polygon([(sx,H-30),(sx-10,H-30),(sx,H-58)], fill=C("6fae7e")); d.polygon([(sx,H-40),(sx-8,H-40),(sx,H-62)], fill=C("7dbd8c"))
    return im

def hell():
    im=grad(C("4a1f24"),C("7a2a20")); d=ImageDraw.Draw(im,"RGBA")
    d.rectangle([0,H-26,W,H], fill=C("3a1418"))
    for x in range(0,W,18):
        d.ellipse([x,H-28,x+14,H-20], fill=random.choice([C("ff5a2c"),C("ff8a3c"),C("ffb24d")]))
    d.line([0,H-26,W,H-26], fill=C("ff7a3c"), width=2)
    for _ in range(7):
        x=random.randint(10,W-10); h=random.randint(14,34)
        d.polygon([(x-8,H-26),(x+8,H-26),(x,H-26-h)], fill=C("2a1216"))
    for _ in range(30):
        x=random.randint(0,W); y=random.randint(0,H-30); d.ellipse([x,y,x+1,y+1], fill=(255,160,90,120))
    return im

for nm,fn in {"bg_meadow":meadow,"bg_cave":cave,"bg_dungeon":dungeon,"bg_snow":snow,"bg_hell":hell}.items():
    fn().resize((W*3,H*3), Image.NEAREST).save(os.path.join(OUT,nm+".png"))
print("battle bg done")
