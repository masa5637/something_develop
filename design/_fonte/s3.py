from kit import *
b = Builder()
Y=2000
b.create(T("3 · Cartas e decks", 28, "W6", GOLD, family=MIN, x=0, y=Y-70))
MON=[("蒼焔のドラゴン","300族","5","竜","⚔ 250","◆ 50"),("鋼鉄の騎士","200族","3","騎","⚔ 100","◆ 100"),("影の暗殺者","150族","2","影","⚔ 130","◆ 20"),
     ("森の精霊","100族","1","精","⚔ 60","◆ 40"),("岩の巨人","200族","3","巨","⚔ 50","◆ 150")]
SPL=[("雷刃の呪文","2","✦","相手モンスター1体に100のダメージ"),("癒しの光","1","✚","自分のプレイヤー（HP）に200の回復"),
     ("破滅の宣告","4","✖","相手モンスター1体を破壊（即死）させる"),("業火の嵐","3","❋","相手モンスター全体に80のダメージ")]
def mon(parent, m): return b.inst(C["CM"], parent, props=dict(zip(["Name","Tier","Cost","Glyph","ATK","DEF"],m)))
def spl(parent, s_): return b.inst(C["CS"], parent, props=dict(zip(["Name","Cost","Glyph","Effect"],s_)))

# 11 My cards
s = screen(b, "11 マイカード", 0, Y, tab="カード")
c = body(b, s, [navtitle("マイカード","18枚のカード", action="+"), segmented(["すべて","モンスター","魔法"],0),
    F("grid",[],layout="horizontal",wrap=True,gap=6,crossGap=10,sizingH="fill",sizingV="hug")], gap=14)
g = ref_child(c,"children/2/id")
for i in range(9):
    if i in (2,5,7): spl(g, SPL[[2,5,7].index(i)])
    else: mon(g, MON[[0,1,3,4,6,8].index(i) % 5])

# 12 Card detail
s = screen(b, "12 カード詳細", 450, Y, glow=GOLD)
c = body(b, s, [navtitle("カード詳細", back="マイカード"),
    F("big",[
        row("top",[F("gem",[T("5",20,"Heavy","#FFFFFF",family=NUM)],w=40,h=40,cornerRadius=20,fill=DEF,stroke="#E5F0FF",strokeWeight=1.5,layout="horizontal",mainAlign="center",crossAlign="center"),
                   T("モンスター・300族",14,"W6",GOLD)],mainAlign="spaceBetween"),
        F("art",[T("竜",120,"W6",GOLD2,family=MIN)],h=230,sizingH="fill",cornerRadius=16,fills=[{"type":"radialGradient","stops":["#8A66D8","#1E1438"]}],layout="horizontal",mainAlign="center",crossAlign="center"),
        T("蒼焔のドラゴン",24,"W6",TEXT,textAlign="center",sizingH="fill"),
        row("stats",[panel("a",[T("攻撃力",12,"W6",MUTED),T("250",28,"Heavy",ATK,family=NUM)],gap=2,crossAlign="center",fill=BG),
                     panel("d",[T("防御力",12,"W6",MUTED),T("50",28,"Heavy",DEF,family=NUM)],gap=2,crossAlign="center",fill=BG)],gap=10),
    ],w=300,layout="vertical",gap=12,padding=16,sizingV="hug",cornerRadius=22,fills=[{"type":"linearGradient","stops":["#2A2448","#17152A"],"from":[0,0],"to":[0,1]}],stroke=GOLD,strokeWeight=2,
      effects=[{"type":"dropShadow","color":"#C9B87A40","offset":[0,12],"radius":40}]),
    row("actions",[],gap=10)], gap=18, pad=(8,24,24,24))
b.cmds.append({"command":"node.set","params":{"ids":[c],"props":{"crossAlign":"center"}}})
a = ref_child(c,"children/2/id")
b.inst(C["BS"], a, props={"Label":"編集"}, sizingH="fill")
b.inst(C["BS"], a, props={"Label":"複製"}, sizingH="fill")
b.inst(C["BD"], a, props={"Label":"削除"}, sizingH="fill")

# 13 Create monster
def slider(name, val, frac, color):
    return F("slider "+name,[row("h",[T(name,14,"W6"),T(str(val),18,"Heavy",color,family=NUM)],mainAlign="spaceBetween"),
        F("track",[R("fill",int(342*frac),6,x=0,y=0,fill=color,cornerRadius=3),E("knob",22,22,x=int(342*frac)-11,y=-8,fill="#FFFFFF",effects=[{"type":"dropShadow","color":"#00000066","offset":[0,2],"radius":6}])],h=6,sizingH="fill",fill=SURF2,cornerRadius=3)],
        layout="vertical",gap=10,sizingH="fill",sizingV="hug")
s = screen(b, "13 カード作成・モンスター", 900, Y)
c = body(b, s, [navtitle("カードを作成", back="キャンセル"), segmented(["モンスター","魔法"],0),
    row("img",[F("pick",[T("＋",26,"W3",GOLD),T("画像",11,"W6",MUTED)],w=84,h=84,cornerRadius=16,fill=SURF,stroke=GOLD+"88",strokeWeight=1.5,dashes=[5,4],layout="vertical",mainAlign="center",crossAlign="center",gap=2),
               slot("name")],gap=14),
    label("族（ATK + DEF の合計）"), row("tiers",[chip("100"),chip("150"),chip("200"),chip("300",True)],gap=8),
    slider("攻撃力 ATK",250,250/300,ATK), slider("防御力 DEF",50,50/300,DEF),
    panel("check",[row("c",[T("✓ 合計 300 = 300族",14,"W6",HEAL,sizingH="fill"),T("召喚コスト 5",14,"W6",GOLD)])],pad=14,fill=HEAL+"14",stroke=HEAL+"55"),
    slot("btn")], gap=14)
b.inst(C["TF"], ref_child(c,"children/2/children/1/id"), props={"Label":"カード名","Value":"蒼焔のドラゴン"}, sizingH="fill")
b.inst(C["BP"], ref_child(c,"children/8/id"), props={"Label":"保存する"}, sizingH="fill")

# 14 Create spell
s = screen(b, "14 カード作成・魔法", 1350, Y)
c = body(b, s, [navtitle("カードを作成", back="キャンセル"), segmented(["モンスター","魔法"],1), slot("name"),
    label("対象"), F("targets",[chip("相手モンスター1体",True,ARC),chip("相手モンスター全体"),chip("自分のモンスター1体"),chip("相手プレイヤー"),chip("自分のプレイヤー")],layout="horizontal",wrap=True,gap=8,crossGap=8,sizingH="fill",sizingV="hug"),
    label("効果"), F("actions",[chip("破壊"),chip("ダメージ",True,ARC),chip("回復"),chip("ATK上昇"),chip("ATK下降")],layout="horizontal",wrap=True,gap=8,crossGap=8,sizingH="fill",sizingV="hug"),
    row("value",[T("数値",14,"W6",sizingH="fill"),F("stepper",[T("−",20,"W6",GOLD),T("100",20,"Heavy",TEXT,family=NUM),T("＋",20,"W6",GOLD)],h=44,w=150,cornerRadius=12,fill=SURF,stroke=BORDER,strokeWeight=1,layout="horizontal",mainAlign="spaceAround",crossAlign="center")]),
    panel("preview",[T("相手モンスター1体に100のダメージ",15,"W6",TEXT),T("発動コスト 2（対象 1 ＋ 効果 1）",13,"W3",GOLD)],gap=6,pad=14,fill=ARC+"1A",stroke=ARC+"66"),
    slot("btn")], gap=13)
b.inst(C["TF"], ref_child(c,"children/2/id"), props={"Label":"カード名","Value":"雷刃の呪文"}, sizingH="fill")
b.inst(C["BP"], ref_child(c,"children/9/id"), props={"Label":"保存する"}, sizingH="fill")

# 15 My decks
def deckcard(name, n, mon, spl_, ok):
    bar = F("bar",[R("f",int(310*n/25),6,x=0,y=0,fill=GOLD if ok else ATK,cornerRadius=3)],h=6,sizingH="fill",fill=SURF2,cornerRadius=3)
    badge = F("badge",[T("バトル可" if ok else "条件未達",11,"W6",HEAL if ok else ATK)],h=24,cornerRadius=12,padding=[0,10,0,10],layout="horizontal",crossAlign="center",fill=(HEAL if ok else ATK)+"22")
    return panel("deck "+name,[row("h",[T(name,18,"W6",sizingH="fill"),badge]),
        row("m",[T(f"{n} / 25枚",13,"W6",GOLD),T(f"モンスター {mon}・魔法 {spl_}",13,"W3",MUTED)],mainAlign="spaceBetween"), bar],gap=10)
s = screen(b, "15 マイデッキ", 1800, Y, tab="デッキ")
body(b, s, [navtitle("マイデッキ","3個のデッキ", action="+"), deckcard("炎の軍勢",22,14,8,True), deckcard("氷結の守り",25,15,10,True), deckcard("試作デッキ",9,6,3,False)], gap=14)

# 16 Deck edit
def rule(t, ok): return row("rule",[T("✓" if ok else "✕",14,"W6",HEAL if ok else ATK),T(t,13,"W3",TEXT if ok else ATK,sizingH="fill")],gap=8)
s = screen(b, "16 デッキ編集", 2250, Y)
c = body(b, s, [navtitle("炎の軍勢", back="マイデッキ"),
    panel("rules",[rule("25枚以内（22枚）",True),rule("モンスター5枚以上（14枚）",True),rule("魔法5枚以上（8枚）",True),rule("300族は2枚まで（2枚）",True)],gap=8,pad=14),
    segmented(["デッキ内 22","所持カード 18"],0),
    F("grid",[],layout="horizontal",wrap=True,gap=6,crossGap=10,sizingH="fill",sizingV="hug"), slot("btn")], gap=14)
g = ref_child(c,"children/3/id")
mon(g,MON[0]); mon(g,MON[1]); spl(g,SPL[0]); mon(g,MON[2]); spl(g,SPL[3]); mon(g,MON[4])
b.inst(C["BP"], ref_child(c,"children/4/id"), props={"Label":"カードを追加"}, sizingH="fill")

# 17 Add card sheet
s = screen(b, "17 カードを追加（シート）", 2700, Y)
b.create(R("dim",390,844,x=0,y=0,fill="#000000AA"), s)
def addrow(name, sub, glyph, col, state):
    btn = F("add",[T("＋" if state=="add" else "上限",15 if state=="add" else 11,"W6","#1A1408" if state=="add" else DIM)],w=44,h=36,cornerRadius=12,
            layout="horizontal",mainAlign="center",crossAlign="center",**({"fill":GOLD} if state=="add" else {"fill":SURF2}))
    return row("r "+name,[F("thumb",[T(glyph,20,"W6",GOLD2,family=MIN)],w=44,h=56,cornerRadius=8,fills=[{"type":"radialGradient","stops":[col,"#1E1438"]}],layout="horizontal",mainAlign="center",crossAlign="center"),
        F("t",[T(name,15,"W6"),T(sub,12,"W3",MUTED)],layout="vertical",gap=3,sizingH="fill",sizingV="hug"),btn])
b.create(F("sheet",[F("grab",[],w=40,h=5,cornerRadius=3,fill=DIM),
    row("h",[T("カードを追加",20,"W6",sizingH="fill"),T("完了",16,"W6",GOLD)]),
    segmented(["すべて","モンスター","魔法"],0),
    addrow("蒼焔のドラゴン","300族・コスト5・⚔250 ◆50","竜","#7A5AC0","limit"),
    addrow("森の精霊","100族・コスト1・⚔60 ◆40","精","#5A9A70","add"),
    addrow("岩の巨人","200族・コスト3・⚔50 ◆150","巨","#7A6A50","add"),
    addrow("癒しの光","魔法・コスト1・HP200回復","✚","#5FBF8A","add"),
    addrow("破滅の宣告","魔法・コスト4・破壊","✖","#9A70E0","add"),
    T("300族は2枚まで入れられます",12,"W3",DIM,textAlign="center",sizingH="fill")],
  w=390,h=600,x=0,y=244,fill=SURF,cornerRadius=[28,28,0,0],layout="vertical",gap=16,padding=[10,24,34,24],crossAlign="center"), s)
b.inst(C["HI"], s, 0, 810)

# 18 Delete account alert
s = screen(b, "18 アカウント削除の確認", 3150, Y, tab="設定")
b.create(R("dim",390,844,x=0,y=0,fill="#000000B3"), s)
b.create(F("alert",[T("アカウントを削除しますか？",17,"W6",TEXT,textAlign="center",sizingH="fill"),
    T("カード・デッキ・対戦の記録はすべて削除され、元に戻せません。続けるにはパスワードを入力してください。",13,"W3",MUTED,textAlign="center",sizingH="fill",lineHeight=19),
    F("pw",[T("パスワード",15,"W3",DIM)],h=40,sizingH="fill",cornerRadius=10,fill=BG,stroke=BORDER,strokeWeight=1,layout="horizontal",crossAlign="center",padding=[0,12,0,12]),
    row("btns",[F("cancel",[T("キャンセル",16,"W6",GOLD)],h=44,sizingH="fill",cornerRadius=12,fill=SURF2,layout="horizontal",mainAlign="center",crossAlign="center"),
                F("del",[T("削除する",16,"W6","#FFFFFF")],h=44,sizingH="fill",cornerRadius=12,fill=ATK,layout="horizontal",mainAlign="center",crossAlign="center")],gap=10)],
  w=300,x=45,y=300,fill=SURF,cornerRadius=20,stroke=BORDER,strokeWeight=1,layout="vertical",gap=14,padding=20,sizingV="hug"), s)
r=b.run("Cartas e decks"); print(str(r)[:200])
