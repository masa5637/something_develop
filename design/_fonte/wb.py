from wkit import *
b = Builder()
b.cmds.append({"command":"page.select","params":{"id":PB}})
b.cmds.append({"command":"page.setBackground","params":{"id":PB,"color":"#08070D"}})
if __name__ == "__main__": b.create(T("Web 4 · Batalha", 32, "W6", GOLD, family=MIN, x=0, y=-80))
CX, CW = 348, 764
FX = [CX + (CW-600)//2 + i*124 for i in range(5)]
OY, MY = 120, 392
OPP=[("影","影の暗殺者","⚔130","◆20","HP 150"),("巨","岩の巨人","⚔50","◆150","HP 200"),("騎","鋼鉄の騎士","⚔100","◆100","HP 200")]
MINE=[("竜","蒼焔のドラゴン","⚔250","◆50","HP 300"),("騎","鋼鉄の騎士","⚔100","◆100","HP 200"),("精","森の精霊","⚔60","◆40","HP 100")]
HAND=[("M",("鋼鉄の騎士","200族","3","騎","⚔ 100","◆ 100")),("S",("雷刃の呪文","2","✦","相手モンスター1体に100のダメージ")),("M",("蒼焔のドラゴン","300族","5","竜","⚔ 250","◆ 50")),
      ("S",("癒しの光","1","✚","自分のプレイヤー（HP）に200の回復")),("M",("森の精霊","100族","1","精","⚔ 60","◆ 40"))]
def gems(n, mx=10): return [{"type":"star","name":f"g{i}","width":14,"height":14,"x":i*17,"y":0,"props":{"pointCount":4,"innerRadius":0.45,"fill":DEF if i<n else "#2A2540"}} for i in range(mx)]
def pcard(name, who, hp, cost, deck, hand, col, lab):
    pct=hp/2000; hc = HEAL if pct>0.6 else (GOLD if pct>0.3 else ATK)
    return panel(name,[row("h",[F("av",[T(lab,22,"W6","#FFFFFF",family=MIN)],w=52,h=52,cornerRadius=26,fills=[{"type":"linearGradient","stops":[col,"#2A2540"],"from":[0,0],"to":[1,1]}],stroke=col,strokeWeight=2,layout="horizontal",mainAlign="center",crossAlign="center"),
            F("t",[T(who,16,"W6"),T(f"{hp} / 2000",15,"Bold",hc,family=NUM)],layout="vertical",gap=2,sizingH="fill",sizingV="hug")],gap=14),
        F("hp",[R("f",int(256*pct),10,x=0,y=0,fill=hc,cornerRadius=5)],h=10,sizingH="fill",fill="#0B0A12",cornerRadius=5,stroke="#2A2540",strokeWeight=1),
        row("g",[F("gems",gems(cost),w=170,h=14),T(f"コスト {cost}",12,"W6",DEF)],mainAlign="spaceBetween"),
        row("m",[T(f"山札 {deck}",12,"W3",MUTED),T(f"手札 {hand}",12,"W3",MUTED)],gap=16)],gap=12,pad=18,w=300,sizingH="fixed")
LOG=[("あなた","鋼鉄の騎士を召喚！",GOLD),("CPU","影の暗殺者が森の精霊を攻撃！ 70ダメージ",ATK),("CPU","岩の巨人を召喚！",ATK),("あなた","癒しの光でHPが200回復",HEAL),("あなた","ターン 6 開始",MUTED)]
def base(name, x, y, turn_me=True, hover=2, opp_hp=1450, log=LOG):
    s = wscreen(b, name, x, y, nav=None, glow=ARC)
    b.create(F("bar",[T("ARCANA",22,"W6",GOLD,family=MIN,letterSpacing=5),
        row("mid",[F("pill",[T("あなたのターン" if turn_me else "相手のターン",14,"W6","#1A1408" if turn_me else TEXT)],h=34,cornerRadius=17,padding=[0,18,0,18],layout="horizontal",crossAlign="center",sizingH="hug",
                      **({"fills":[{"type":"linearGradient","stops":[GOLD2,GOLD]}]} if turn_me else {"fill":ATK+"55","stroke":ATK,"strokeWeight":1})),T("ターン 6",14,"W3",MUTED)],gap=14,sizingH="fill",mainAlign="center"),
        row("r",[gbtn("降参",h=36,kind="danger",size=14),gbtn("ターン終了",h=36,size=14,kind="primary" if turn_me else "ghost")],gap=10,sizingH="hug")],
        w=1440,h=64,x=0,y=0,fill="#0B0A12F2",stroke="#2A2540",strokeBottomWeight=1,layout="horizontal",crossAlign="center",padding=[0,24,0,24],gap=24), s)
    b.create(F("left",[pcard("opp","CPU（中）",opp_hp,4,12,4,ATK,"敵"),
        panel("log",[T("バトルログ",14,"W6",GOLD)]+[F("l",[T(w,11,"W6",c),T(t,13,"W3",TEXT,width=250)],layout="vertical",gap=2,sizingH="fill",sizingV="hug") for w,t,c in log],gap=12,pad=18,w=300,sizingH="fixed"),
        pcard("me","アルカナ使い",1850,5,9,5,GOLD,"ア")],w=300,x=24,y=88,layout="vertical",gap=16,sizingV="hug"), s)
    for nm,yy,tint,lab in [("oppzone",OY-14,ATK,"相手のフィールド"),("myzone",MY-14,GOLD,"あなたのフィールド")]:
        kids=[R("zbg",CW,174,x=0,y=0,fill=tint+"0D",cornerRadius=20,stroke=tint+"33",strokeWeight=1),T(lab,11,"W6",tint+"AA",x=16,y=-1+0)]
        kids += [R(f"slot{i}",104,146,x=FX[i]-CX,y=14,fills=[],cornerRadius=12,stroke="#3A306088",strokeWeight=1,dashes=[5,5]) for i in range(5)]
        b.create(F(nm,kids,w=CW,h=174,x=CX,y=yy), s)
    b.create(F("vs",[R("l1",300,1,fill=GOLD+"44"),T("VS",14,"W6",GOLD,family=MIN,letterSpacing=4),R("l2",300,1,fill=GOLD+"44")],w=CW,h=40,x=CX,y=OY+174,layout="horizontal",gap=16,mainAlign="center",crossAlign="center"), s)
    refs={"s":s,"opp":[],"mine":[],"hand":[]}
    for i,(g,n,a,d,h) in enumerate(OPP): refs["opp"].append(b.inst(WFC, s, FX[i], OY, props={"Glyph":g,"Name":n,"ATK":a,"DEF":d,"HP":h}))
    for i,(g,n,a,d,h) in enumerate(MINE): refs["mine"].append(b.inst(WFC, s, FX[i], MY, props={"Glyph":g,"Name":n,"ATK":a,"DEF":d,"HP":h}))
    hx = CX + (CW - (5*110+4*16))//2
    for i,(k,d) in enumerate(HAND):
        comp = C["CM"] if k=="M" else C["CS"]
        props = dict(zip(["Name","Tier","Cost","Glyph","ATK","DEF"],d)) if k=="M" else dict(zip(["Name","Cost","Glyph","Effect"],d))
        lift = 24 if (hover==i and turn_me) else 0
        r = b.inst(comp, s, hx+i*126, 640-lift, props=props)
        if hover==i and turn_me: b.cmds.append({"command":"node.set","params":{"ids":[r],"props":{"effects":[{"type":"dropShadow","color":GOLD+"AA","offset":[0,0],"radius":22}],"strokeWeight":2.5}}})
        if not turn_me: b.cmds.append({"command":"node.set","params":{"ids":[r],"props":{"opacity":0.55}}})
        refs["hand"].append(r)
    b.create(T("あなたの手札　コスト 5",12,"W6",MUTED,x=CX,y=600,width=CW,textAlign="center",textAutoResize="height"), s)
    return refs

def detail(s, kind="m"):
    if kind=="m":
        kids=[T("カード詳細",13,"W6",MUTED),F("art",[T("竜",84,"W6",GOLD2,family=MIN)],h=170,sizingH="fill",cornerRadius=14,fills=[{"type":"radialGradient","stops":["#8A66D8","#1E1438"]}],layout="horizontal",mainAlign="center",crossAlign="center"),
              T("蒼焔のドラゴン",20,"W6"),T("モンスター・300族・召喚コスト 5",13,"W3",GOLD),
              row("st",[panel("a",[T("攻撃力",11,"W6",MUTED),T("250",22,"Heavy",ATK,family=NUM)],gap=2,crossAlign="center",fill=BG,pad=10),panel("d",[T("防御力",11,"W6",MUTED),T("50",22,"Heavy",DEF,family=NUM)],gap=2,crossAlign="center",fill=BG,pad=10)],gap=8),
              T("ダメージ = 攻撃力 − 相手の防御力",12,"W3",MUTED),gbtn("召喚する（コスト5）",h=44,size=14)]
    b.create(F("detail",kids,w=280,x=1136,y=88,layout="vertical",gap=12,padding=18,sizingV="hug",fill=SURF+"F2",cornerRadius=20,stroke=GOLD+"66",strokeWeight=1), s)

if __name__ == "__main__":
    r = base("WB01 バトル・自分のターン", 0, 0); detail(r["s"])
    print(str(b.run("Web batalha base"))[:100])
