#!/usr/bin/env python3
# 캐릭터 외형 프리셋 확장 — 머리스타일/색 + 의상색 + 액세서리로 12종 생성
import os, colorsys
from PIL import Image, ImageDraw
ROOT=os.environ.get("LIFEGAME_ROOT","/home/user/LifeGame"); SPR=os.path.join(ROOT,"assets","sprites")
G,SCALE=32,6
def hsv(h,s,v,a=255):
    r,g,b=colorsys.hsv_to_rgb((h%360)/360.0,s,v); return (int(r*255),int(g*255),int(b*255),a)
def disc(d,cx,cy,r,c): d.ellipse([cx-r,cy-r,cx+r,cy+r],fill=c)
def px(d,x,y,c): d.rectangle([x,y,x,y],fill=c)
SKIN=[(255,224,200,255),(247,206,170,255),(232,184,144,255),(205,150,110,255)]
INK=(54,46,60,255)

def draw_player(hair_style, hair, cloth, skin=0, acc=None, cloth2=None):
    im=Image.new("RGBA",(G,G),(0,0,0,0)); d=ImageDraw.Draw(im)
    d.ellipse([8,29,24,31],fill=(0,0,0,40))
    sk=SKIN[skin]; cl=cloth; cl2=cloth2 or tuple(int(c*0.8) if i<3 else c for i,c in enumerate(cloth))
    # 망토/몸
    d.polygon([(9,20),(23,20),(25,31),(7,31)],fill=cl)
    d.rectangle([10,20,22,31],fill=cl)
    d.polygon([(13,20),(19,20),(18,31),(14,31)],fill=cl2)  # 안쪽 옷
    disc(d,16,21,1,hsv(48,0.9,1.0))  # 브로치
    # 머리(얼굴)
    disc(d,16,12,8,sk)
    # 머리카락 스타일
    if hair_style=="short":
        d.pieslice([8,3,24,18],180,360,fill=hair); d.rectangle([8,3,24,8],fill=hair)
    elif hair_style=="long":
        d.pieslice([8,3,24,18],180,360,fill=hair); d.rectangle([8,3,24,8],fill=hair)
        d.rectangle([7,8,10,22],fill=hair); d.rectangle([22,8,25,22],fill=hair)  # 옆머리
    elif hair_style=="spiky":
        d.rectangle([8,5,24,9],fill=hair)
        for x in range(8,25,3): d.polygon([(x,7),(x+1,1),(x+3,7)],fill=hair)
    elif hair_style=="bob":
        d.pieslice([7,2,25,20],180,360,fill=hair); d.rectangle([7,3,25,12],fill=hair)
        d.ellipse([8,4,24,20],fill=sk); d.rectangle([7,3,25,7],fill=hair)
        d.rectangle([7,7,9,15],fill=hair); d.rectangle([23,7,25,15],fill=hair)
    elif hair_style=="pony":
        d.pieslice([8,3,24,18],180,360,fill=hair); d.rectangle([8,3,24,8],fill=hair)
        d.ellipse([22,8,28,20],fill=hair)  # 뒤로 묶은 머리
    elif hair_style=="hat":  # 모자(머리 거의 가림)
        d.pieslice([8,3,24,16],180,360,fill=hair)
        d.polygon([(6,9),(16,1),(26,9)],fill=cl); d.rectangle([5,9,27,11],fill=cl2)
        disc(d,16,3,1,hsv(48,0.9,1.0))
    # 눈/볼/입
    disc(d,13,13,1,INK); disc(d,19,13,1,INK)
    px(d,13,12,(255,255,255,230)); px(d,19,12,(255,255,255,230))
    disc(d,11,15,1,(255,150,170,180)); disc(d,21,15,1,(255,150,170,180))
    d.arc([14,15,18,18],0,180,fill=(150,90,100,255))
    if acc=="glasses":
        d.rectangle([11,12,15,14],outline=INK); d.rectangle([17,12,21,14],outline=INK); d.line([15,13,17,13],fill=INK)
    return im.resize((G*SCALE,G*SCALE),Image.NEAREST)

# 프리셋 12종 (스타일·색 다양화)
PRESETS=[
 ("short", hsv(28,0.6,0.45), hsv(280,0.45,0.95), 0, None),    # 0 갈색단발/보라
 ("spiky", hsv(0,0,0.12),    hsv(210,0.5,0.9),  1, None),     # 1 흑발스파이크/파랑
 ("short", hsv(45,0.7,0.95), hsv(130,0.45,0.85),0, None),     # 2 금발/초록
 ("long",  hsv(330,0.55,0.95),hsv(0,0.55,0.92), 0, None),     # 3 핑크롱헤어/빨강
 ("bob",   hsv(210,0.6,0.85),hsv(330,0.5,0.95), 1, None),     # 4 파란보브/핑크
 ("pony",  hsv(0,0,0.95),    hsv(175,0.5,0.85), 2, None),     # 5 백발포니/청록
 ("hat",   hsv(30,0.6,0.4),  hsv(45,0.8,0.95),  0, None),     # 6 금색마법사모자
 ("spiky", hsv(280,0.6,0.8), hsv(20,0.6,0.9),   0, None),     # 7 보라스파이크/주황
 ("long",  hsv(28,0.6,0.3),  hsv(255,0.5,0.9),  3, None),     # 8 흑갈색롱/남보라(어두운피부)
 ("short", hsv(140,0.5,0.7), hsv(330,0.45,0.95),1, "glasses"),# 9 민트머리+안경/핑크
 ("bob",   hsv(0,0.7,0.6),   hsv(200,0.5,0.9),  2, None),     # 10 빨강보브/하늘
 ("hat",   hsv(260,0.5,0.4), hsv(280,0.6,0.85), 1, None),     # 11 보라모자
]
if __name__=="__main__":
    for i,(hs,hc,cc,sk,ac) in enumerate(PRESETS):
        draw_player(hs,hc,cc,sk,ac).save(os.path.join(SPR,"player_%d.png"%i))
    # 기본 player.png = 0번
    draw_player(*PRESETS[0][:1],PRESETS[0][1],PRESETS[0][2],PRESETS[0][3],PRESETS[0][4]).save(os.path.join(SPR,"player.png"))
    print("players regenerated:", len(PRESETS))
