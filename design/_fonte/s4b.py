from battle import *
import math
b = Builder()
b.cmds.append({"command":"page.select","params":{"id":4}})

def dmg(s, text, x, y, color=ATK, size=40):
    b.create(T(text,size,"Heavy",color,family=NUM,x=x,y=y,strokes=[{"type":"solid","color":"#FFFFFF"}],strokeWeight=1.5,
               effects=[{"type":"dropShadow","color":color+"CC","offset":[0,0],"radius":16},{"type":"dropShadow","color":"#000000AA","offset":[0,3],"radius":4}]), s)

def ring(s, cxp, cyp, r_, color, w=2, dash=None, op=1):
    p = dict(stroke=color, strokeWeight=w, opacity=op)
    if dash: p["dashes"]=dash
    b.create(E("ring",r_*2,r_*2,x=cxp-r_,y=cyp-r_,**p), s)

def burst(s, cxp, cyp, r_, c1, c2, points=12, op=1):
    b.create({"type":"star","name":"burst","width":r_*2,"height":r_*2,"x":cxp-r_,"y":cyp-r_,
              "props":{"pointCount":points,"innerRadius":0.42,"fills":[{"type":"radialGradient","stops":[c1,c2]}],"opacity":op}}, s)

def glowdot(s, x, y, r_, c):
    b.create(E("spark",r_*2,r_*2,x=x-r_,y=y-r_,fills=[{"type":"radialGradient","stops":[c,c+"00"]}]), s)

# B02 召喚
r = base(b, "B02 召喚エフェクト", 450, 0, mine=MINE+[("騎","⚔100","200")], hand_lift=None, log="鋼鉄の騎士を召喚！（コスト3）")
X = cx(3); s = r["s"]
b.create(R("pillar",70,330,x=X-35,y=MY_Y-200,fills=[{"type":"linearGradient","stops":[GOLD2+"00",GOLD2+"99",GOLD+"00"],"from":[0.5,0],"to":[0.5,1]}],cornerRadius=35), s)
ring(s, X, MY_Y+45, 58, GOLD, 2); ring(s, X, MY_Y+45, 74, GOLD2, 1, [3,6], 0.7); ring(s, X, MY_Y+45, 44, ARC, 1.5, None, 0.8)
for dx,dy,rr in [(-40,-30,6),(42,-50,5),(-30,80,4),(36,70,6),(0,-90,5),(-55,20,3),(56,10,4)]: glowdot(s, X+dx, MY_Y+45+dy, rr, GOLD2)
b.create(T("召喚！",26,"W6",GOLD2,family=MIN,x=X-40,y=MY_Y-60,effects=[{"type":"dropShadow","color":GOLD+"CC","offset":[0,0],"radius":14}]), s)
b.cmds.append({"command":"node.set","params":{"ids":[r["mine"][3]],"props":{"effects":[{"type":"dropShadow","color":GOLD2,"offset":[0,0],"radius":24}]}}})

# B03 対象選択
r = base(b, "B03 攻撃・対象を選択", 900, 0, log="攻撃するモンスターを選択中")
s = r["s"]
b.cmds.append({"command":"node.set","params":{"ids":[r["mine"][0]],"props":{"y":MY_Y-12,"effects":[{"type":"dropShadow","color":GOLD2,"offset":[0,0],"radius":20}],"strokeWeight":3}}})
for i in range(3):
    ring(s, cx(i), OPP_Y+45, 50, ATK, 2, [6,5])
    b.cmds.append({"command":"node.set","params":{"ids":[r["opp"][i]],"props":{"stroke":ATK,"effects":[{"type":"dropShadow","color":ATK+"AA","offset":[0,0],"radius":14}]}}})
x0,y0 = cx(0), MY_Y-12; x1,y1 = cx(1), OPP_Y+96
b.create({"type":"vector","name":"aim","x":0,"y":0,"path":f"M{x0} {y0} Q {x0+40} {(y0+y1)/2} {x1} {y1}","props":{"fills":[],"stroke":GOLD2,"strokeWeight":3,"dashes":[8,6],"endCap":"triangleArrow"}}, s)
b.create(T("◎",34,"W6",ATK,x=cx(1)-17,y=OPP_Y+22,effects=[{"type":"dropShadow","color":ATK,"offset":[0,0],"radius":10}]), s)
banner(b, s, "攻撃する相手を選んでください", "蒼焔のドラゴン ⚔250　キャンセルするにはもう一度タップ", GOLD, y=300)

# B04 攻撃エフェクト
r = base(b, "B04 攻撃エフェクト", 1350, 0, opp_hp=1450, log="蒼焔のドラゴンが鋼鉄の騎士を攻撃！ 150ダメージ！", attacked=(0,))
s = r["s"]; T2 = cx(2); TY = OPP_Y+45
b.cmds.append({"command":"node.set","params":{"ids":[r["mine"][0]],"props":{"opacity":1,"y":OPP_Y+110,"x":cx(2)-60,"rotation":-12,"effects":[{"type":"dropShadow","color":ATK,"offset":[0,0],"radius":22}]}}})
b.create(R("trail",40,140,x=cx(2)-70,y=OPP_Y+150,fills=[{"type":"linearGradient","stops":[ATK+"00",ATK+"88"],"from":[0.5,1],"to":[0.5,0]}],cornerRadius=20,rotation=-12), s)
burst(s, T2, TY, 70, "#FFFFFF", ATK+"00", 14)
for k,(w,dx,dy,op) in enumerate([(150,0,0,1),(120,-10,-16,0.7),(110,12,16,0.6)]):
    b.create(R("slash",w,6,x=T2-w/2+dx,y=TY+dy,fills=[{"type":"linearGradient","stops":["#FFFFFF00","#FFFFFF",ATK,ATK+"00"]}],cornerRadius=3,rotation=35,opacity=op), s)
b.cmds.append({"command":"node.set","params":{"ids":[r["opp"][2]],"props":{"rotation":-7,"x":SLOT_X[2]+6,"effects":[{"type":"dropShadow","color":ATK,"offset":[0,0],"radius":18}]}}})
b.create(R("hitflash",64,90,x=SLOT_X[2]+6,y=OPP_Y,fill=ATK+"55",cornerRadius=10,rotation=-7), s)
for dx,dy,rr in [(-60,-20,4),(58,-34,5),(-44,40,3),(50,44,4),(10,-60,3),(70,6,3)]: glowdot(s, T2+dx, TY+dy, rr, "#FFD0C0")
dmg(s, "−150", T2-52, OPP_Y-48)
b.create(T("ATK 250 − DEF 100 = 150",11,"W6",TEXT,x=T2-70,y=OPP_Y-8,effects=[{"type":"dropShadow","color":"#000000","offset":[0,1],"radius":3}]), s)

# B05 防御エフェクト
r = base(b, "B05 防御エフェクト", 1800, 0, log="鋼鉄の騎士が岩の巨人を攻撃！ 0ダメージ！", opp=[("影","⚔130","150"),("巨","⚔50","200"),("騎","⚔100","50")])
s = r["s"]; T1 = cx(1)
b.cmds.append({"command":"node.set","params":{"ids":[r["mine"][1]],"props":{"y":OPP_Y+118,"x":cx(1)-40,"rotation":4,"effects":[{"type":"dropShadow","color":DEF,"offset":[0,0],"radius":16}]}}})
b.create({"type":"polygon","name":"shield","width":110,"height":120,"x":T1-55,"y":TY-60,"props":{"pointCount":6,"fills":[{"type":"radialGradient","stops":[DEF+"10",DEF+"66"]}],"stroke":"#CFE4FF","strokeWeight":2.5,"rotation":0,
    "effects":[{"type":"dropShadow","color":DEF,"offset":[0,0],"radius":24}]}}, s)
ring(s, T1, TY+70, 46, "#CFE4FF", 2, None, 0.9); ring(s, T1, TY+70, 62, DEF, 1.5, [4,5], 0.6)
burst(s, T1, TY+66, 30, "#FFFFFF", DEF+"00", 8)
for dx,dy,rr in [(-50,60,3),(52,58,4),(-36,88,3),(40,90,3),(0,100,4)]: glowdot(s, T1+dx, TY+dy, rr, "#CFE4FF")
b.create(F("guard",[T("ガード！",18,"W6","#FFFFFF"),T("DEF 150",12,"Bold","#CFE4FF",family=NUM)],x=T1-50,y=OPP_Y-58,w=100,layout="vertical",crossAlign="center",gap=0,sizingV="hug",
      effects=[{"type":"dropShadow","color":DEF,"offset":[0,0],"radius":14}]), s)
dmg(s, "0", T1+46, OPP_Y-6, DEF, 30)
b.create(T("ATK 100 − DEF 150 → 0",11,"W6",TEXT,x=T1-62,y=OPP_Y+100,effects=[{"type":"dropShadow","color":"#000000","offset":[0,1],"radius":3}]), s)

# B06 直接攻撃
r = base(b, "B06 直接攻撃", 2250, 0, opp=[], opp_hp=1200, log="蒼焔のドラゴンが直接攻撃！ 250ダメージ！")
s = r["s"]
b.cmds.append({"command":"node.set","params":{"ids":[r["mine"][0]],"props":{"y":200,"x":40,"rotation":-14,"effects":[{"type":"dropShadow","color":ATK,"offset":[0,0],"radius":24}]}}})
b.create(R("ghost",int(298*0.125),10,x=16+60+int(298*0.6),y=108+22,fill="#FFFFFFCC",cornerRadius=5), s)
b.create(R("vignette",390,844,x=0,y=0,fills=[{"type":"radialGradient","stops":[ATK+"00",ATK+"00",ATK+"88"]}]), s)
burst(s, 40, 132, 56, "#FFFFFF", ATK+"00", 12)
dmg(s, "−250", 150, 150, ATK, 52)
banner(b, s, "ダイレクトアタック！", "相手のフィールドにモンスターがいない", ATK, y=330)
print(str(b.run("Efeitos 1"))[:150])
