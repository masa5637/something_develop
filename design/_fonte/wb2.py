from wb import *
import random
def dmg(s, text, x, y, color=ATK, size=48):
    b.create(T(text,size,"Heavy",color,family=NUM,x=x,y=y,strokes=[{"type":"solid","color":"#FFFFFF"}],strokeWeight=1.5,
               effects=[{"type":"dropShadow","color":color+"CC","offset":[0,0],"radius":18},{"type":"dropShadow","color":"#000000AA","offset":[0,3],"radius":4}]), s)
def ring(s, cx_, cy_, r_, color, w=2, dash=None, op=1):
    p=dict(stroke=color,strokeWeight=w,opacity=op)
    if dash: p["dashes"]=dash
    b.create(E("ring",r_*2,r_*2,x=cx_-r_,y=cy_-r_,**p), s)
def glowdot(s, x, y, r_, c): b.create(E("spark",r_*2,r_*2,x=x-r_,y=y-r_,fills=[{"type":"radialGradient","stops":[c,c+"00"]}]), s)
def burst(s, cx_, cy_, r_, c1, c2, pts=14): b.create({"type":"star","name":"burst","width":r_*2,"height":r_*2,"x":cx_-r_,"y":cy_-r_,"props":{"pointCount":pts,"innerRadius":0.42,"fills":[{"type":"radialGradient","stops":[c1,c2]}]}}, s)
def side(s, title, lines, col):
    b.create(F("detail",[T(title,13,"W6",MUTED)]+[T(t,14 if i else 18,"W6" if i==0 else "W3",col if i==0 else TEXT,width=244) for i,t in enumerate(lines)],w=280,x=1136,y=88,layout="vertical",gap=10,padding=18,sizingV="hug",fill=SURF+"F2",cornerRadius=20,stroke=col+"66",strokeWeight=1), s)
fcx = lambda i: FX[i]+52; fcy = lambda yy: yy+73

# WB02 Attack
LOGA=[("あなた","蒼焔のドラゴンが鋼鉄の騎士を攻撃！ 150ダメージ！",GOLD)]+LOG[:4]
r = base("WB02 攻撃エフェクト", 1540, 0, hover=None, log=LOGA); s=r["s"]; X,Yc=fcx(2),fcy(OY)
b.cmds.append({"command":"node.set","params":{"ids":[r["mine"][0]],"props":{"x":X-140,"y":OY+150,"rotation":-14,"effects":[{"type":"dropShadow","color":ATK,"offset":[0,0],"radius":24}]}}})
b.create(R("trail",56,190,x=X-160,y=OY+210,fills=[{"type":"linearGradient","stops":[ATK+"00",ATK+"88"],"from":[0.5,1],"to":[0.5,0]}],cornerRadius=28,rotation=-14), s)
burst(s, X, Yc, 95, "#FFFFFF", ATK+"00")
for w,dx,dy,op in [(200,0,0,1),(160,-14,-22,0.7),(150,16,22,0.6)]:
    b.create(R("slash",w,7,x=X-w/2+dx,y=Yc+dy,fills=[{"type":"linearGradient","stops":["#FFFFFF00","#FFFFFF",ATK,ATK+"00"]}],cornerRadius=4,rotation=35,opacity=op), s)
b.cmds.append({"command":"node.set","params":{"ids":[r["opp"][2]],"props":{"rotation":-7,"x":FX[2]+8,"effects":[{"type":"dropShadow","color":ATK,"offset":[0,0],"radius":20}]}}})
random.seed(2)
for k in range(8): glowdot(s, X+random.randint(-90,90), Yc+random.randint(-80,80), random.randint(3,6), "#FFD0C0")
dmg(s, "−150", X+60, OY-6)
side(s, "攻撃の計算", ["−150 ダメージ","蒼焔のドラゴン ATK 250","鋼鉄の騎士 DEF 100","250 − 100 = 150","鋼鉄の騎士の残りHP 50"], ATK)

# WB03 Defense
LOGD=[("あなた","鋼鉄の騎士が岩の巨人を攻撃！ 0ダメージ！",GOLD)]+LOG[:4]
r = base("WB03 防御エフェクト", 3080, 0, hover=None, log=LOGD); s=r["s"]; X,Yc=fcx(1),fcy(OY)
b.cmds.append({"command":"node.set","params":{"ids":[r["mine"][1]],"props":{"x":X-40,"y":OY+168,"rotation":5,"effects":[{"type":"dropShadow","color":DEF,"offset":[0,0],"radius":18}]}}})
b.create({"type":"polygon","name":"shield","width":160,"height":176,"x":X-80,"y":Yc-88,"props":{"pointCount":6,"fills":[{"type":"radialGradient","stops":[DEF+"10",DEF+"66"]}],"stroke":"#CFE4FF","strokeWeight":3,"effects":[{"type":"dropShadow","color":DEF,"offset":[0,0],"radius":28}]}}, s)
ring(s, X, Yc+96, 60, "#CFE4FF", 2, None, 0.9); ring(s, X, Yc+96, 82, DEF, 1.5, [5,6], 0.6)
burst(s, X, Yc+92, 40, "#FFFFFF", DEF+"00", 8)
b.create(F("guard",[T("ガード！",24,"W6","#FFFFFF")],x=X-60,y=Yc-24,w=120,layout="horizontal",mainAlign="center",sizingV="hug",effects=[{"type":"dropShadow","color":DEF,"offset":[0,0],"radius":16}]), s)
dmg(s, "0", X+76, OY-10, DEF, 40)
side(s, "防御の計算", ["ガード成功","鋼鉄の騎士 ATK 100","岩の巨人 DEF 150","100 − 150 → 0 ダメージ","防御力が攻撃力以上なら無傷"], DEF)

# WB04 Spell
LOGS=[("あなた","雷刃の呪文を発動！ 影の暗殺者に100ダメージ！",ARC)]+LOG[:4]
r = base("WB04 魔法発動", 0, 1000, hover=None, log=LOGS); s=r["s"]; X,Yc=fcx(0),fcy(OY)
b.create(R("dim",CW,520,x=CX,y=88,fill="#0B061A66",cornerRadius=20), s)
ring(s, X, Yc, 92, ARC, 3); ring(s, X, Yc, 74, "#C9A8FF", 1.2, [4,6]); ring(s, X, Yc, 112, ARC, 1.2, None, 0.5)
b.create({"type":"star","name":"sigil","width":150,"height":150,"x":X-75,"y":Yc-75,"props":{"fills":[],"stroke":"#C9A8FF","strokeWeight":1.4,"pointCount":6,"innerRadius":0.55}}, s)
b.create({"type":"vector","name":"bolt","x":0,"y":0,"path":f"M{X+90} {Yc-200} L{X+28} {Yc-80} L{X+58} {Yc-77} L{X-6} {Yc+16} L{X+14} {Yc-62} L{X-14} {Yc-65} Z",
          "props":{"fills":[{"type":"linearGradient","stops":["#FFFFFF","#C9A8FF"]}],"effects":[{"type":"dropShadow","color":ARC,"offset":[0,0],"radius":22}]}}, s)
for dx,dy in [(-70,-50),(64,40),(-40,70),(80,-14),(0,-96)]: glowdot(s, X+dx, Yc+dy, 4, "#E0D0FF")
dmg(s, "−100", X+80, OY-4, ARC, 44)
sc = b.inst(C["CS"], s, CX+CW//2-55, 300, props={"Name":"雷刃の呪文","Cost":"2","Glyph":"✦","Effect":"相手モンスター1体に100のダメージ"}, effects=[{"type":"dropShadow","color":ARC,"offset":[0,0],"radius":34}], rotation=-4)
side(s, "魔法", ["雷刃の呪文","相手モンスター1体に100のダメージ","発動コスト 2（対象1＋効果1）","影の暗殺者 HP 150 → 50"], ARC)

# WB05 Victory
r = base("WB05 勝利", 1540, 1000, hover=None, opp_hp=0); s=r["s"]
b.create(R("dim",1440,900,x=0,y=0,fill="#08070DDD"), s)
b.create({"type":"star","name":"rays","width":900,"height":900,"x":270,"y":-60,"props":{"pointCount":20,"innerRadius":0.15,"fills":[{"type":"radialGradient","stops":[GOLD2+"55",GOLD+"00"]}]}}, s)
b.create(F("modal",[T("VICTORY",16,"W6",GOLD,letterSpacing=12),T("勝利",96,"W6",GOLD2,family=MIN,effects=[{"type":"dropShadow","color":GOLD,"offset":[0,0],"radius":30}]),
    F("sum",[row("r1",[T("対戦相手",15,"W3",MUTED),T("CPU（中）",15,"W6")],mainAlign="spaceBetween"),row("r2",[T("ターン数",15,"W3",MUTED),T("9",15,"W6")],mainAlign="spaceBetween"),
             row("r3",[T("残りHP",15,"W3",MUTED),T("1850 / 2000",15,"W6",HEAL)],mainAlign="spaceBetween")],w=380,layout="vertical",gap=12,padding=22,sizingV="hug",fill=SURF+"EE",cornerRadius=18,stroke=GOLD+"66",strokeWeight=1),
    row("btns",[gbtn("もう一度対戦",w=200),gbtn("ホームへ戻る",w=200,kind="secondary")],gap=14,sizingH="hug")],
  w=560,x=440,y=200,layout="vertical",gap=20,crossAlign="center",sizingV="hug"), s)
print(str(b.run("Web batalha efeitos"))[:100])
