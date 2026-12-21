from kit import *
SLOT_X = [19 + i*72 for i in range(5)]
OPP_Y, MY_Y = 196, 386
OPP = [("影","⚔130","150"),("巨","⚔50","200"),("騎","⚔100","200")]
MINE = [("竜","⚔250","300"),("騎","⚔100","200"),("精","⚔60","100")]
HAND = [("M",("鋼鉄の騎士","200族","3","騎","⚔ 100","◆ 100")),("S",("雷刃の呪文","2","✦","相手モンスター1体に100のダメージ")),
        ("M",("蒼焔のドラゴン","300族","5","竜","⚔ 250","◆ 50")),("S",("癒しの光","1","✚","自分のプレイヤー（HP）に200の回復")),
        ("M",("森の精霊","100族","1","精","⚔ 60","◆ 40"))]

def gems(n, mx=10):
    return [{"type":"star","name":f"g{i}","width":12,"height":12,"x":i*14,"y":0,"props":{"pointCount":4,"innerRadius":0.45,"fill":DEF if i<n else "#2A2540"}} for i in range(mx)]

def strip(name, who, hp, cost, deck, hand, y, color, label_):
    pct = hp/2000
    hpcol = HEAL if pct>0.6 else (GOLD if pct>0.3 else ATK)
    return F(name,[
        F("avatar",[T(label_,20,"W6","#FFFFFF",family=MIN)],w=48,h=48,x=0,y=0,cornerRadius=24,fills=[{"type":"linearGradient","stops":[color,"#2A2540"],"from":[0,0],"to":[1,1]}],stroke=color,strokeWeight=2,layout="horizontal",mainAlign="center",crossAlign="center"),
        T(who,14,"W6",TEXT,x=60,y=0),
        T(f"{hp} / 2000",13,"Bold",hpcol,family=NUM,x=270,y=0,width=88,textAlign="right"),
        R("hpbg",298,10,x=60,y=22,fill="#0B0A12",cornerRadius=5,stroke="#2A2540",strokeWeight=1),
        R("hp",int(298*pct),10,x=60,y=22,fills=[{"type":"linearGradient","stops":[hpcol,hpcol+"AA"]}],cornerRadius=5),
        F("gems",gems(cost),w=140,h=12,x=60,y=40),
        T(f"コスト {cost}　山札 {deck}　手札 {hand}",11,"W3",MUTED,x=210,y=38,width=148,textAlign="right"),
    ],w=358,h=54,x=16,y=y)

def zone(name, y, tint):
    kids=[R("zbg",358,104,x=0,y=0,fill=tint+"0F",cornerRadius=16,stroke=tint+"33",strokeWeight=1)]
    for i,x in enumerate(SLOT_X):
        kids.append(R(f"slot{i}",64,90,x=x-16,y=7,fills=[],cornerRadius=10,stroke="#3A306088",strokeWeight=1,dashes=[4,4]))
    return F(name,kids,w=358,h=104,x=16,y=y)

def base(b, name, x, y, turn="me", glow=ARC, hand_lift=None, my_hp=1850, opp_hp=1450, opp=OPP, mine=MINE, attacked=(), log="あなたの鋼鉄の騎士が召喚された！"):
    s = screen(b, name, x, y, glow=glow)
    b.create(F("arena",[E("floor",600,300,x=-105,y=230,fills=[{"type":"radialGradient","stops":["#3A2A7044","#00000000"]}])],w=390,h=844,x=0,y=0), s)
    mine_turn = turn=="me"
    b.create(F("pill",[T("あなたのターン" if mine_turn else "相手のターン",13,"W6","#1A1408" if mine_turn else TEXT)],h=30,x=16,y=60,cornerRadius=15,padding=[0,14,0,14],
               layout="horizontal",crossAlign="center",sizingH="hug",**({"fills":[{"type":"linearGradient","stops":[GOLD2,GOLD]}]} if mine_turn else {"fill":ATK+"55","stroke":ATK,"strokeWeight":1})), s)
    b.create(T("ターン 6",12,"W3",MUTED,x=150,y=67), s)
    b.create(F("surrender",[T("降参",13,"W6",ATK)],w=56,h=30,x=236,y=60,cornerRadius=10,stroke=ATK+"AA",strokeWeight=1,layout="horizontal",mainAlign="center",crossAlign="center"), s)
    b.create(F("endturn",[T("ターン終了",13,"W6","#1A1408" if mine_turn else DIM)],w=82,h=30,x=298,y=60,cornerRadius=10,layout="horizontal",mainAlign="center",crossAlign="center",
               **({"fill":GOLD} if mine_turn else {"fill":SURF2})), s)
    b.create(strip("opp","CPU（中）",opp_hp,4,12,4,108,ATK,"敵"), s)
    for i in range(4):
        b.create(R(f"back{i}",14,20,x=322+i*9,y=170,fills=[{"type":"linearGradient","stops":["#4A3A80","#1E1A3A"]}],cornerRadius=3,stroke=GOLD+"88",strokeWeight=1), s)
    b.create(zone("oppzone",OPP_Y-7,ATK), s)
    b.create(F("log",[T(log,12,"W3",TEXT)],h=30,x=16,y=MY_Y-74+20,w=358,cornerRadius=15,fill="#0B0A12CC",stroke="#2A2540",strokeWeight=1,layout="horizontal",mainAlign="center",crossAlign="center"), s)
    b.create(zone("myzone",MY_Y-7,GOLD), s)
    b.create(strip("me","アルカナ使い",my_hp,5,9,5,MY_Y+110,GOLD,"ア"), s)
    refs = {"s": s, "opp": [], "mine": []}
    for i,(g,a,h) in enumerate(opp):
        refs["opp"].append(b.inst(C["FC"], s, SLOT_X[i], OPP_Y, props={"Glyph":g,"ATK":a,"HP":h}))
    for i,(g,a,h) in enumerate(mine):
        r = b.inst(C["FC"], s, SLOT_X[i], MY_Y, props={"Glyph":g,"ATK":a,"HP":h})
        if i in attacked: b.cmds.append({"command":"node.set","params":{"ids":[r],"props":{"opacity":0.5}}})
        refs["mine"].append(r)
    # mão em leque
    xs=[8,78,148,218,288]; rots=[10,5,0,-5,-10]; ys=[630,614,608,614,630]
    for i,(k,d) in enumerate(HAND):
        comp = C["CM"] if k=="M" else C["CS"]
        props = dict(zip(["Name","Tier","Cost","Glyph","ATK","DEF"],d)) if k=="M" else dict(zip(["Name","Cost","Glyph","Effect"],d))
        yy = ys[i] - (36 if hand_lift==i else 0)
        r = b.inst(comp, s, xs[i], yy, props=props, rotation=rots[i])
        if not mine_turn: b.cmds.append({"command":"node.set","params":{"ids":[r],"props":{"opacity":0.6}}})
        if hand_lift==i: b.cmds.append({"command":"node.set","params":{"ids":[r],"props":{"effects":[{"type":"dropShadow","color":GOLD+"AA","offset":[0,0],"radius":22}],"strokeWeight":2.5}}})
        refs.setdefault("hand",[]).append(r)
    return refs

def banner(b, s, text, sub=None, color=GOLD, y=300):
    kids=[T(text,16,"W6",color)]
    if sub: kids.append(T(sub,12,"W3",MUTED))
    b.create(F("banner",kids,w=300,x=45,y=y,cornerRadius=16,fill="#0B0A12E6",stroke=color,strokeWeight=1.5,layout="vertical",gap=4,padding=[10,16,10,16],crossAlign="center",sizingV="hug",
               effects=[{"type":"dropShadow","color":color+"66","offset":[0,0],"radius":24}]), s)

def cx(i): return SLOT_X[i]+32
