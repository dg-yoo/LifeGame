#!/usr/bin/env python3
# 마을 환경 소품 추가 — 더 풍성한 분위기(코지 픽셀 스타일 유지)
import os
from PIL import Image, ImageDraw
ROOT=os.environ.get("LIFEGAME_ROOT","/home/user/LifeGame"); OUT=os.path.join(ROOT,"assets","town")
SCALE=3
INK=(62,52,64,255)
def C(h): return tuple(int(h[i:i+2],16) for i in (0,2,4))+(255,)
def shade(c,f): return (int(c[0]*f),int(c[1]*f),int(c[2]*f),c[3])
def newimg(w,h): return Image.new("RGBA",(w,h),(0,0,0,0))
def shadow(d,w,h): d.ellipse([w*0.12,h-9,w*0.88,h-1],fill=(0,0,0,55))
def orect(d,box,fill,ow=2): d.rectangle(box,fill=fill); d.rectangle(box,outline=INK,width=ow)

def bush():
    W,H=34,26; im=newimg(W,H); d=ImageDraw.Draw(im,"RGBA"); shadow(d,W,H)
    g=C("6fae53"); g2=C("8fd06f")
    for (cx,cy,r) in [(10,16,9),(24,16,9),(17,11,10)]:
        d.ellipse([cx-r,cy-r,cx+r,cy+r],fill=g)
    d.ellipse([13,8,21,16],fill=g2)
    for (x,y) in [(8,18),(26,17),(17,7)]: d.ellipse([x,y,x+2,y+2],fill=C("ff5d7a"))
    return im
def rock():
    W,H=28,22; im=newimg(W,H); d=ImageDraw.Draw(im,"RGBA"); shadow(d,W,H)
    g=C("9aa3ad")
    d.polygon([(4,H-3),(7,8),(15,4),(23,9),(24,H-3)],fill=g)
    d.polygon([(4,H-3),(7,8),(15,4),(23,9),(24,H-3)],outline=INK)
    d.line([(15,4),(13,H-4)],fill=shade(g,0.8)); d.polygon([(15,4),(23,9),(17,12)],fill=shade(g,1.15)[:3]+(255,))
    return im
def flowers():
    W,H=30,18; im=newimg(W,H); d=ImageDraw.Draw(im,"RGBA"); shadow(d,W,H)
    d.ellipse([2,H-7,W-2,H-1],fill=C("7bbd5e"))
    cols=[C("ff5d7a"),C("ffd166"),C("8fb3ff"),C("c89aff")]
    for i,x in enumerate(range(5,W-3,7)):
        d.line([(x,H-4),(x,8)],fill=C("4f8a3a"))
        c=cols[i%len(cols)]
        for a in range(0,360,72):
            import math; px=x+int(2.4*math.cos(math.radians(a))); py=7+int(2.4*math.sin(math.radians(a)))
            d.ellipse([px-1,py-1,px+1,py+1],fill=c)
        d.ellipse([x-1,6,x+1,8],fill=C("fff3a0"))
    return im
def crate():
    W,H=24,24; im=newimg(W,H); d=ImageDraw.Draw(im,"RGBA"); shadow(d,W,H)
    orect(d,[3,5,W-3,H-3],C("b9885c"),2)
    d.line([(3,5),(W-3,H-3)],fill=shade(C("b9885c"),0.7)); d.line([(W-3,5),(3,H-3)],fill=shade(C("b9885c"),0.7))
    d.rectangle([3,5,W-3,H-3],outline=INK)
    return im
def bench():
    W,H=34,20; im=newimg(W,H); d=ImageDraw.Draw(im,"RGBA"); shadow(d,W,H)
    w=C("c79a6a")
    orect(d,[3,8,W-3,12],w,1); orect(d,[3,3,W-3,6],w,1)
    d.rectangle([5,12,8,H-2],fill=shade(w,0.8)); d.rectangle([W-8,12,W-5,H-2],fill=shade(w,0.8))
    return im
def hay():
    W,H=30,24; im=newimg(W,H); d=ImageDraw.Draw(im,"RGBA"); shadow(d,W,H)
    y=C("e8c45a")
    d.ellipse([3,4,W-3,H-2],fill=y); d.ellipse([3,4,W-3,H-2],outline=INK)
    for yy in range(8,H-4,4): d.line([(5,yy),(W-5,yy)],fill=shade(y,0.82))
    d.rectangle([6,9,W-6,12],fill=C("b98a3a"))
    return im
def pond():
    W,H=40,26; im=newimg(W,H); d=ImageDraw.Draw(im,"RGBA")
    d.ellipse([2,4,W-2,H-2],fill=C("6fae53"))
    d.ellipse([5,7,W-5,H-5],fill=C("5fb8d8")); d.ellipse([5,7,W-5,H-5],outline=C("3f93b8"))
    d.ellipse([12,11,20,15],fill=(255,255,255,90))
    for (x,y) in [(26,16),(30,12)]: d.ellipse([x,y,x+5,y+3],fill=C("7bbd5e"))  # 수련잎
    return im
def lantern():
    W,H=16,34; im=newimg(W,H); d=ImageDraw.Draw(im,"RGBA"); shadow(d,W,H)
    d.rectangle([6,12,9,H-3],fill=C("6b4a30"))
    orect(d,[3,3,W-3,12],C("ffd98a"),1)
    d.ellipse([5,5,W-5,10],fill=C("fff3a0"))
    d.polygon([(3,3),(W//2,0),(W-3,3)],fill=C("8a5a36"))
    return im

PROPS={"bush":bush(),"rock":rock(),"flowers":flowers(),"crate":crate(),
       "bench":bench(),"hay":hay(),"pond":pond(),"lantern":lantern()}
if __name__=="__main__":
    for n,im in PROPS.items():
        im.resize((im.width*SCALE,im.height*SCALE),Image.NEAREST).save(os.path.join(OUT,n+".png"))
    print("props added:", list(PROPS))
