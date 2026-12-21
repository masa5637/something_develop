from wkit import *
b = Builder()
b.cmds.append({"command":"page.select","params":{"id":PW}})
Y=3240
b.create(T("Web 3 · Cartas e decks", 32, "W6", GOLD, family=MIN, x=0, y=Y-80))
MON=[("蒼焔のドラゴン","300族","5","竜","⚔ 250","◆ 50"),("鋼鉄の騎士","200族","3","騎","⚔ 100","◆ 100"),("影の暗殺者","150族","2","影","⚔ 130","◆ 20"),
     ("森の精霊","100族","1","精","⚔ 60","◆ 40"),("岩の巨人","200族","3","巨","⚔ 50","◆ 150")]
SPL=[("雷刃の呪文","2","✦","相手モンスター1体に100のダメージ"),("癒しの光","1","✚","自分のプレイヤー（HP）に200の回復"),
     ("破滅の宣告","4","✖","相手モンスター1体を破壊（即死）させる"),("業火の嵐","3","❋","相手モンスター全体に80のダメージ")]
def mon(p, m): return b.inst(C["CM"], p, props=dict(zip(["Name","Tier","Cost","Glyph","ATK","DEF"],m)))
def spl(p, s_): return b.inst(C["CS"], p, props=dict(zip(["Name","Cost","Glyph","Effect"],s_)))
def side(title, items):
    return F("grp "+title,[label(title)]+[row(t,[F("chk",[T("✓",11,"W6","#1A1408")] if on else [],w=18,h=18,cornerRadius=5,layout="horizontal",mainAlign="center",crossAlign="center",**({"fill":GOLD} if on else {"stroke":DIM,"strokeWeight":1.5})),T(t,14,"W3",TEXT if on else MUTED)],gap=10) for t,on in items],layout="vertical",gap=10,sizingH="fill",sizingV="hug")

# W08 My cards
s = wscreen(b, "W08 マイカード", 0, Y, nav="マイカード")
c = wbody(b, s, [h1("マイカード","18枚のカード",right=gbtn("＋ カードを作成",h=44,size=15)),
    row("cols",[panel("filters",[side("種類",[("すべて",True),("モンスター",False),("魔法",False)]),side("族",[("100族",False),("150族",False),("200族",True),("300族",True)]),
                    side("並び替え",[("コストが低い順",True),("作成日が新しい順",False)])],w=220,sizingH="fixed",gap=22,pad=20),
                F("grid",[],layout="horizontal",wrap=True,gap=16,crossGap=18,sizingH="fill",sizingV="hug")],gap=28,crossAlign="min")], gap=24)
g = ref_child(c,"children/1/children/1/id")
seq=[("m",0),("m",1),("s",0),("m",2),("m",3),("s",2),("m",4),("m",1),("s",3),("m",0),("s",1),("m",2),("m",4),("m",3)]
for k,i in seq: (mon if k=="m" else spl)(g, (MON if k=="m" else SPL)[i])

def wslider(name, val, frac, color, w=560):
    return F("slider "+name,[row("h",[T(name,15,"W6"),T(str(val),20,"Heavy",color,family=NUM)],mainAlign="spaceBetween"),
        F("track",[R("fill",int(w*frac),6,x=0,y=0,fill=color,cornerRadius=3),E("knob",22,22,x=int(w*frac)-11,y=-8,fill="#FFFFFF")],w=w,h=6,fill=SURF2,cornerRadius=3)],
        layout="vertical",gap=12,sizingH="fill",sizingV="hug")
def bigcard(kind="m"):
    if kind=="m":
        top=row("top",[F("gem",[T("5",20,"Heavy","#FFFFFF",family=NUM)],w=40,h=40,cornerRadius=20,fill=DEF,stroke="#E5F0FF",strokeWeight=1.5,layout="horizontal",mainAlign="center",crossAlign="center"),T("モンスター・300族",14,"W6",GOLD)],mainAlign="spaceBetween")
        art=F("art",[T("竜",110,"W6",GOLD2,family=MIN)],h=200,sizingH="fill",cornerRadius=16,fills=[{"type":"radialGradient","stops":["#8A66D8","#1E1438"]}],layout="horizontal",mainAlign="center",crossAlign="center")
        foot=row("stats",[panel("a",[T("攻撃力",12,"W6",MUTED),T("250",26,"Heavy",ATK,family=NUM)],gap=2,crossAlign="center",fill=BG,pad=12),panel("d",[T("防御力",12,"W6",MUTED),T("50",26,"Heavy",DEF,family=NUM)],gap=2,crossAlign="center",fill=BG,pad=12)],gap=10)
        name,stroke,grad="蒼焔のドラゴン",GOLD,["#2A2448","#17152A"]
    else:
        top=row("top",[F("gem",[T("2",20,"Heavy","#FFFFFF",family=NUM)],w=40,h=40,cornerRadius=20,fill=DEF,stroke="#E5F0FF",strokeWeight=1.5,layout="horizontal",mainAlign="center",crossAlign="center"),T("魔法",14,"W6","#C9A8FF")],mainAlign="spaceBetween")
        art=F("art",[T("✦",96,"W6","#FFFFFF")],h=200,sizingH="fill",cornerRadius=16,fills=[{"type":"radialGradient","stops":["#C9A8FF","#3A2066"]}],layout="horizontal",mainAlign="center",crossAlign="center")
        foot=panel("eff",[T("相手モンスター1体に100のダメージ",15,"W6",TEXT,textAlign="center",sizingH="fill")],fill=BG,pad=14)
        name,stroke,grad="雷刃の呪文",ARC,["#3A2160","#17152A"]
    return F("preview",[T("プレビュー",13,"W6",MUTED),F("big",[top,art,T(name,22,"W6",TEXT,textAlign="center",sizingH="fill"),foot],w=320,layout="vertical",gap=12,padding=16,sizingV="hug",cornerRadius=22,
        fills=[{"type":"linearGradient","stops":grad,"from":[0,0],"to":[0,1]}],stroke=stroke,strokeWeight=2,effects=[{"type":"dropShadow","color":stroke+"40","offset":[0,12],"radius":40}])],
        layout="vertical",gap=12,w=360,sizingV="hug",crossAlign="center")

# W09 Create monster
s = wscreen(b, "W09 カード作成・モンスター", 1540, Y, nav="マイカード", h=980)
c = wbody(b, s, [h1("カードを作成",right=T("‹ マイカードに戻る",15,"W6",GOLD)),
    row("cols",[panel("form",[segmented(["モンスター","魔法"],0),
        row("img",[F("pick",[T("＋",30,"W3",GOLD),T("画像をドロップ",12,"W6",MUTED)],w=140,h=140,cornerRadius=18,fill=SURF2,stroke=GOLD+"88",strokeWeight=1.5,dashes=[6,5],layout="vertical",mainAlign="center",crossAlign="center",gap=4),slot("name")],gap=20,crossAlign="min"),
        label("族（ATK + DEF の合計）"),row("tiers",[chip("100"),chip("150"),chip("200"),chip("300",True)],gap=10,sizingH="hug"),
        wslider("攻撃力 ATK",250,250/300,ATK),wslider("防御力 DEF",50,50/300,DEF),
        panel("check",[row("c",[T("✓ 合計 300 = 300族",15,"W6",HEAL,sizingH="fill"),T("召喚コスト 5",15,"W6",GOLD)])],pad=16,fill=HEAL+"14",stroke=HEAL+"55"),
        row("btns",[gbtn("キャンセル",w=180,kind="secondary"),gbtn("保存する",w=220)],gap=12,mainAlign="max")],gap=18,pad=32,sizingH="fill"),
     bigcard("m")],gap=40,crossAlign="min")], gap=24)
b.inst(C["TF"], ref_child(c,"children/1/children/0/children/1/children/1/id"), props={"Label":"カード名","Value":"蒼焔のドラゴン"}, sizingH="fill")

# W10 Create spell
s = wscreen(b, "W10 カード作成・魔法", 3080, Y, nav="マイカード", h=980)
c = wbody(b, s, [h1("カードを作成",right=T("‹ マイカードに戻る",15,"W6",GOLD)),
    row("cols",[panel("form",[segmented(["モンスター","魔法"],1),slot("name"),
        label("対象"),F("targets",[chip("相手モンスター1体",True,ARC),chip("相手モンスター全体"),chip("自分のモンスター1体"),chip("相手プレイヤー（HP）"),chip("自分のプレイヤー（HP）")],layout="horizontal",wrap=True,gap=10,crossGap=10,sizingH="fill",sizingV="hug"),
        label("効果"),F("acts",[chip("破壊"),chip("ダメージ",True,ARC),chip("回復"),chip("ATK上昇"),chip("ATK下降")],layout="horizontal",wrap=True,gap=10,crossGap=10,sizingH="fill",sizingV="hug"),
        row("value",[T("数値（最大300）",15,"W6",sizingH="fill"),F("stepper",[T("−",20,"W6",GOLD),T("100",20,"Heavy",TEXT,family=NUM),T("＋",20,"W6",GOLD)],h=44,w=160,cornerRadius=12,fill=SURF2,stroke=BORDER,strokeWeight=1,layout="horizontal",mainAlign="spaceAround",crossAlign="center")]),
        panel("cost",[row("c",[T("発動コスト",15,"W6",sizingH="fill"),T("対象 1 ＋ 効果 1 ＝ 2",15,"W6",GOLD)])],pad=16,fill=ARC+"1A",stroke=ARC+"66"),
        row("btns",[gbtn("キャンセル",w=180,kind="secondary"),gbtn("保存する",w=220)],gap=12,mainAlign="max")],gap=18,pad=32,sizingH="fill"),
     bigcard("s")],gap=40,crossAlign="min")], gap=24)
b.inst(C["TF"], ref_child(c,"children/1/children/0/children/1/id"), props={"Label":"カード名","Value":"雷刃の呪文"}, sizingH="fill")

# W11 Decks
Y2=Y+1180
def deckcard(name, n, mon_, spl_, ok, glyphs):
    badge = F("badge",[T("バトル可" if ok else "条件未達",12,"W6",HEAL if ok else ATK)],h=26,cornerRadius=13,padding=[0,12,0,12],layout="horizontal",crossAlign="center",fill=(HEAL if ok else ATK)+"22")
    fan = F("fan",[F(f"c{i}",[T(g,26,"W6",GOLD2,family=MIN)],w=58,h=80,x=20+i*44,y=8+abs(i-1)*6,cornerRadius=8,rotation=(1-i)*8,fills=[{"type":"radialGradient","stops":["#7A5AC0","#2A1F50"]}],stroke=GOLD,strokeWeight=1,layout="horizontal",mainAlign="center",crossAlign="center") for i,g in enumerate(glyphs)],w=200,h=100)
    return panel("deck "+name,[fan,row("h",[T(name,20,"W6",sizingH="fill"),badge]),
        row("m",[T(f"{n} / 25枚",14,"W6",GOLD),T(f"モンスター {mon_}・魔法 {spl_}",14,"W3",MUTED)],mainAlign="spaceBetween"),
        F("bar",[R("f",int(330*n/25),6,x=0,y=0,fill=GOLD if ok else ATK,cornerRadius=3)],h=6,sizingH="fill",fill=SURF2,cornerRadius=3),
        row("act",[gbtn("編集",h=40,kind="ghost",size=14),gbtn("このデッキで対戦",h=40,size=14) if ok else gbtn("カードを追加",h=40,kind="secondary",size=14)],gap=10)],gap=14,pad=24,sizingH="fill")
s = wscreen(b, "W11 マイデッキ", 0, Y2, nav="マイデッキ")
wbody(b, s, [h1("マイデッキ","3個のデッキ",right=gbtn("＋ 新しいデッキ",h=44,size=15)),
    row("grid",[deckcard("炎の軍勢",22,14,8,True,"竜騎影"),deckcard("氷結の守り",25,15,10,True,"巨騎精"),deckcard("試作デッキ",9,6,3,False,"精影✦")],gap=24,crossAlign="min")], gap=28)

# W12 Deck edit
def rule(t, ok): return row("rule",[T("✓" if ok else "✕",15,"W6",HEAL if ok else ATK),T(t,14,"W3",TEXT if ok else ATK,sizingH="fill")],gap=8)
def addrow(name, sub, glyph, col, state):
    btn = F("add",[T("＋ 追加" if state=="add" else "上限",13,"W6","#1A1408" if state=="add" else DIM)],w=84,h=36,cornerRadius=10,layout="horizontal",mainAlign="center",crossAlign="center",**({"fill":GOLD} if state=="add" else {"fill":SURF2}))
    return row("r "+name,[F("thumb",[T(glyph,22,"W6",GOLD2,family=MIN)],w=48,h=64,cornerRadius=8,fills=[{"type":"radialGradient","stops":[col,"#1E1438"]}],layout="horizontal",mainAlign="center",crossAlign="center"),
        F("t",[T(name,15,"W6"),T(sub,12,"W3",MUTED)],layout="vertical",gap=3,sizingH="fill",sizingV="hug"),btn],gap=14)
s = wscreen(b, "W12 デッキ編集", 1540, Y2, nav="マイデッキ", h=1000)
c = wbody(b, s, [h1("炎の軍勢","クリックでデッキから外す・右のリストから追加",right=row("r",[gbtn("名前を変更",h=44,kind="ghost",size=14),gbtn("保存",h=44,size=15)],gap=10,sizingH="hug")),
    row("cols",[F("left",[panel("rules",[row("h",[T("22 / 25枚",22,"Heavy",GOLD,family=NUM,sizingH="fill"),F("ok",[T("バトル可",12,"W6",HEAL)],h=26,cornerRadius=13,padding=[0,12,0,12],fill=HEAL+"22",layout="horizontal",crossAlign="center")]),
                        row("rr",[F("c1",[rule("25枚以内",True),rule("モンスター5枚以上（14枚）",True)],layout="vertical",gap=8,sizingH="fill",sizingV="hug"),F("c2",[rule("魔法5枚以上（8枚）",True),rule("300族は2枚まで（2枚）",True)],layout="vertical",gap=8,sizingH="fill",sizingV="hug")])],gap=14,pad=22),
                    F("grid",[],layout="horizontal",wrap=True,gap=14,crossGap=16,sizingH="fill",sizingV="hug")],layout="vertical",gap=20,sizingH="fill",sizingV="hug"),
                panel("collection",[row("h",[T("所持カード",18,"W6",sizingH="fill"),T("18枚",14,"W3",MUTED)]),segmented(["すべて","モンスター","魔法"],0),
                    addrow("蒼焔のドラゴン","300族・コスト5・⚔250 ◆50","竜","#7A5AC0","limit"),addrow("森の精霊","100族・コスト1・⚔60 ◆40","精","#5A9A70","add"),
                    addrow("岩の巨人","200族・コスト3・⚔50 ◆150","巨","#7A6A50","add"),addrow("癒しの光","魔法・コスト1・HP200回復","✚","#5FBF8A","add"),
                    addrow("破滅の宣告","魔法・コスト4・破壊","✖","#9A70E0","add"),addrow("影の暗殺者","150族・コスト2・⚔130 ◆20","影","#6A4A90","add"),
                    T("300族は2枚まで入れられます",12,"W3",DIM,textAlign="center",sizingH="fill")],w=400,sizingH="fixed",gap=14,pad=22)],gap=28,crossAlign="min")], gap=24)
g = ref_child(c,"children/1/children/0/children/1/id")
for k,i in [("m",0),("m",0),("m",1),("s",0),("m",2),("s",3),("m",4),("m",3),("s",1),("m",1),("m",2),("s",2)]: (mon if k=="m" else spl)(g, (MON if k=="m" else SPL)[i])
print(str(b.run("Web cartas"))[:100])
