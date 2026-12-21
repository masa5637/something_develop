from battle import *
exec(open("s4b.py").read().split("# B02")[0].split("b = Builder()")[1].split("\n",2)[2]) if False else None
b = Builder()
b.cmds.append({"command":"page.select","params":{"id":4}})
def dmg(s, text, x, y, color=ATK, size=40):
    b.create(T(text,size,"Heavy",color,family=NUM,x=x,y=y,strokes=[{"type":"solid","color":"#FFFFFF"}],strokeWeight=1.5,
               effects=[{"type":"dropShadow","color":color+"CC","offset":[0,0],"radius":16},{"type":"dropShadow","color":"#000000AA","offset":[0,3],"radius":4}]), s)
def ring(s, cxp, cyp, r_, color, w=2, dash=None, op=1):
    p = dict(stroke=color, strokeWeight=w, opacity=op)
    if dash: p["dashes"]=dash
    b.create(E("ring",r_*2,r_*2,x=cxp-r_,y=cyp-r_,**p), s)
def glowdot(s, x, y, r_, c):
    b.create(E("spark",r_*2,r_*2,x=x-r_,y=y-r_,fills=[{"type":"radialGradient","stops":[c,c+"00"]}]), s)
Y=1000; TY=OPP_Y+45

# B07 魔法発動
r = base(b, "B07 魔法発動", 0, Y, log="雷刃の呪文を発動！ 影の暗殺者に100ダメージ！")
s = r["s"]; X=cx(0)
b.create(R("dim",390,844,x=0,y=0,fill="#0B061A88"), s)
ring(s, X, TY, 62, ARC, 2.5); ring(s, X, TY, 50, "#C9A8FF", 1, [3,5]); ring(s, X, TY, 76, ARC, 1, None, 0.5)
b.create({"type":"star","name":"sigil","width":104,"height":104,"x":X-52,"y":TY-52,"props":{"fills":[],"stroke":"#C9A8FF","strokeWeight":1.2,"pointCount":6,"innerRadius":0.55,"opacity":0.9}}, s)
b.create({"type":"vector","name":"bolt","x":0,"y":0,"path":f"M{X+60} {TY-150} L{X+18} {TY-60} L{X+40} {TY-58} L{X-4} {TY+10} L{X+10} {TY-48} L{X-10} {TY-50} Z",
          "props":{"fills":[{"type":"linearGradient","stops":["#FFFFFF","#C9A8FF"]}],"effects":[{"type":"dropShadow","color":ARC,"offset":[0,0],"radius":18}]}}, s)
for dx,dy,rr in [(-50,-40,4),(46,30,5),(-30,52,3),(60,-10,3),(0,-70,4)]: glowdot(s, X+dx, TY+dy, rr, "#E0D0FF")
dmg(s, "−100", X+40, OPP_Y-40, ARC, 36)
sc = b.inst(C["CS"], s, 140, 300, props={"Name":"雷刃の呪文","Cost":"2","Glyph":"✦","Effect":"相手モンスター1体に100のダメージ"},
            effects=[{"type":"dropShadow","color":ARC,"offset":[0,0],"radius":30}], rotation=-4)
b.create(T("雷刃の呪文",22,"W6","#E8DAFF",family=MIN,x=128,y=468,effects=[{"type":"dropShadow","color":ARC,"offset":[0,0],"radius":12}]), s)

# B08 破壊
r = base(b, "B08 モンスター破壊", 450, Y, opp=[("影","⚔130","150"),("巨","⚔50","200")], log="影の暗殺者は破壊された！ CPUにコスト1が戻った", attacked=(0,))
s = r["s"]; X=cx(2)
import random; random.seed(4)
for k in range(11):
    w=random.randint(10,26); h=random.randint(14,30)
    b.create(R("shard",w,h,x=X-w/2+random.randint(-58,58),y=TY-h/2+random.randint(-60,50),
               fills=[{"type":"linearGradient","stops":["#5A4890","#1E1A3A"]}],stroke=GOLD+"AA",strokeWeight=1,rotation=random.randint(-70,70),opacity=random.choice([1,0.8,0.6])), s)
b.create({"type":"star","name":"burst","width":120,"height":120,"x":X-60,"y":TY-60,"props":{"pointCount":10,"innerRadius":0.35,"fills":[{"type":"radialGradient","stops":["#FFFFFFCC","#9A70E000"]}]}}, s)
b.create(T("破壊！",30,"W6","#FFFFFF",family=MIN,x=X-45,y=OPP_Y+100,effects=[{"type":"dropShadow","color":ATK,"offset":[0,0],"radius":16}]), s)
b.create(F("refund",[T("＋1 コスト",12,"W6",DEF)],h=24,x=160,y=150,cornerRadius=12,padding=[0,10,0,10],fill="#0B0A12E6",stroke=DEF,strokeWeight=1,layout="horizontal",crossAlign="center",sizingH="hug"), s)

# B09 相手のターン
r = base(b, "B09 相手のターン", 900, Y, turn="opp", log="CPUの影の暗殺者が森の精霊を攻撃！ 70ダメージ！")
s = r["s"]
b.cmds.append({"command":"node.set","params":{"ids":[r["opp"][0]],"props":{"y":OPP_Y+60,"rotation":8,"effects":[{"type":"dropShadow","color":ATK,"offset":[0,0],"radius":20}]}}})
b.create(F("think",[T("相手のターン",18,"W6",TEXT),
    row("dots",[E("d1",8,8,fill=ATK),E("d2",8,8,fill=ATK+"AA"),E("d3",8,8,fill=ATK+"55"),T("CPUが考えています",12,"W3",MUTED)],gap=6,sizingH="hug",mainAlign="center")],
    w=240,x=75,y=520,cornerRadius=18,fill="#0B0A12E6",stroke=ATK+"88",strokeWeight=1,layout="vertical",gap=8,padding=14,crossAlign="center",sizingV="hug"), s)

# B10 勝利
r = base(b, "B10 勝利", 1350, Y, opp=[], opp_hp=0, log="蒼焔のドラゴンが直接攻撃！ 250ダメージ！")
s = r["s"]
b.create(R("dim",390,844,x=0,y=0,fill="#08070DDD"), s)
b.create({"type":"star","name":"rays","width":620,"height":620,"x":-115,"y":40,"props":{"pointCount":18,"innerRadius":0.15,"fills":[{"type":"radialGradient","stops":[GOLD2+"55",GOLD+"00"]}]}}, s)
b.create(T("VICTORY",16,"W6",GOLD,letterSpacing=10,x=0,y=250,width=390,textAlign="center",textAutoResize="height"), s)
b.create(T("勝利",88,"W6",GOLD2,family=MIN,x=0,y=270,width=390,textAlign="center",textAutoResize="height",effects=[{"type":"dropShadow","color":GOLD,"offset":[0,0],"radius":30}]), s)
b.create(F("summary",[row("r1",[T("対戦相手",14,"W3",MUTED),T("CPU（中）",14,"W6")],mainAlign="spaceBetween"),
    row("r2",[T("ターン数",14,"W3",MUTED),T("9",14,"W6")],mainAlign="spaceBetween"),
    row("r3",[T("残りHP",14,"W3",MUTED),T("1850 / 2000",14,"W6",HEAL)],mainAlign="spaceBetween")],
    w=300,x=45,y=420,cornerRadius=18,fill=SURF+"EE",stroke=GOLD+"66",strokeWeight=1,layout="vertical",gap=12,padding=18,sizingV="hug"), s)
bt = b.create(F("btns",[],w=300,x=45,y=600,layout="vertical",gap=12,sizingV="hug"), s)
b.inst(C["BP"], bt, props={"Label":"もう一度対戦"}, sizingH="fill")
b.inst(C["BS"], bt, props={"Label":"ホームへ戻る"}, sizingH="fill")

# B11 敗北
r = base(b, "B11 敗北", 1800, Y, turn="opp", mine=[], my_hp=0, log="CPUの岩の巨人が直接攻撃！ 50ダメージ！")
s = r["s"]
b.create(R("dim",390,844,x=0,y=0,fill="#08070DE6"), s)
b.create(F("crack",[],w=390,h=844,x=0,y=0), s)
b.create({"type":"vector","name":"crackline","x":0,"y":0,"path":"M0 330 L90 345 L140 320 L210 352 L270 330 L390 348","props":{"fills":[],"stroke":"#6B608088","strokeWeight":1.5}}, s)
b.create(T("DEFEAT",16,"W6",DIM,letterSpacing=10,x=0,y=250,width=390,textAlign="center",textAutoResize="height"), s)
b.create(T("敗北",88,"W6","#B8A9C9",family=MIN,x=0,y=270,width=390,textAlign="center",textAutoResize="height",effects=[{"type":"dropShadow","color":"#000000","offset":[0,4],"radius":12}]), s)
b.create(T("デッキを見直して、もう一度挑戦しよう",14,"W3",MUTED,x=0,y=420,width=390,textAlign="center",textAutoResize="height"), s)
bt = b.create(F("btns",[],w=300,x=45,y=600,layout="vertical",gap=12,sizingV="hug"), s)
b.inst(C["BP"], bt, props={"Label":"もう一度対戦"}, sizingH="fill")
b.inst(C["BS"], bt, props={"Label":"デッキを編集"}, sizingH="fill")
print(str(b.run("Efeitos 2"))[:120])
