from kit import *
b = Builder()
Y=1000
b.create(T("2 · Início e partidas", 28, "W6", GOLD, family=MIN, x=0, y=Y-70))

# Home
s = screen(b, "05 ホーム", 0, Y, tab="ホーム", glow=GOLD)
c = body(b, s, [
    row("hello",[F("t",[T("ようこそ、召喚師",14,"W3",MUTED),T("アルカナ使い",28,"W6")],layout="vertical",gap=4,sizingH="fill",sizingV="hug"),
                 F("avatar",[T("ア",20,"W6","#1A1408",family=MIN)],w=48,h=48,cornerRadius=24,fills=[{"type":"linearGradient","stops":[GOLD2,GOLD]}],layout="horizontal",mainAlign="center",crossAlign="center")]),
    panel("resume",[row("r",[F("t",[T("対戦中のゲームがあります",15,"W6"),T("CPU対戦（中）・ターン 6",12,"W3",MUTED)],layout="vertical",gap=4,sizingH="fill",sizingV="hug"),
                    F("btn",[T("再開する",14,"W6","#1A1408")],h=36,cornerRadius=18,padding=[0,16,0,16],fill=GOLD,layout="horizontal",crossAlign="center")])],
          fill="#221B40",stroke=ARC+"88"),
    F("cta",[T("⚔",44,"W6","#1A1408"),F("t",[T("対戦する",26,"W6","#1A1408"),T("CPU対戦・オンライン対戦",13,"W3","#3A2E10")],layout="vertical",gap=4,sizingV="hug",sizingH="fill"),T("›",34,"W3","#1A1408")],
      h=120,sizingH="fill",cornerRadius=22,padding=[0,24,0,24],gap=18,layout="horizontal",crossAlign="center",
      fills=[{"type":"linearGradient","stops":[GOLD2,GOLD,"#8E7A3E"],"from":[0,0],"to":[1,1]}],effects=[{"type":"dropShadow","color":"#C9B87A44","offset":[0,10],"radius":30}]),
    row("tiles",[
        panel("cards",[T("▣",24,"W6",GOLD),T("マイカード",15,"W6"),T("18 枚",13,"W3",MUTED)],gap=6,sizingH="fill"),
        panel("decks",[T("☰",24,"W6",GOLD),T("マイデッキ",15,"W6"),T("3 個",13,"W3",MUTED)],gap=6,sizingH="fill")]),
    T("最近の対戦",17,"W6"),
    panel("recent",[
        row("g1",[F("w",[T("勝利",12,"W6",HEAL)],h=24,cornerRadius=12,padding=[0,10,0,10],fill=HEAL+"22",layout="horizontal",crossAlign="center"),T("CPU対戦（強）",15,"W3",TEXT,sizingH="fill"),T("12/20",12,"W3",DIM)]),
        row("g2",[F("l",[T("敗北",12,"W6",ATK)],h=24,cornerRadius=12,padding=[0,10,0,10],fill=ATK+"22",layout="horizontal",crossAlign="center"),T("オンライン vs ルナ",15,"W3",TEXT,sizingH="fill"),T("12/19",12,"W3",DIM)]),
    ],gap=12),
], gap=18)

# Lobby
s = screen(b, "06 対戦モード", 450, Y, tab="対戦")
modes = []
for g,t,d,col in [("◎","CPU対戦","難易度を選んでCPUと戦う",DEF),("⚔","オンライン対戦","部屋を作ってコードで招待",ARC)]:
    modes.append(F("mode "+t,[F("icon",[T(g,30,"W6","#FFFFFF")],w=64,h=64,cornerRadius=18,fills=[{"type":"linearGradient","stops":[col,"#2A2540"],"from":[0,0],"to":[1,1]}],layout="horizontal",mainAlign="center",crossAlign="center"),
        F("t",[T(t,19,"W6"),T(d,13,"W3",MUTED)],layout="vertical",gap=6,sizingH="fill",sizingV="hug"),T("›",28,"W3",GOLD)],
        layout="horizontal",gap=16,crossAlign="center",padding=20,sizingH="fill",sizingV="hug",cornerRadius=20,fill=SURF,stroke=col+"66",strokeWeight=1.5))
body(b, s, [navtitle("対戦","対戦モードを選択"), *modes,
    panel("rule",[T("デッキのルール",14,"W6",GOLD),T("25枚以内・モンスター5枚以上・魔法5枚以上・300族は2枚まで",13,"W3",MUTED,sizingH="fill")],gap=6,fill="#141226")], gap=18)

# CPU setup
s = screen(b, "07 CPU対戦の準備", 900, Y)
c = body(b, s, [navtitle("CPU対戦", back="対戦"), label("難易度"), segmented(["弱","中","強"],1),
    label("使用するデッキ"), deckrow("炎の軍勢",22,True,True), deckrow("氷結の守り",25,True), deckrow("試作デッキ",9,False),
    F("sp",[],h=20,sizingH="fill"), slot("btn")], gap=14)
b.inst(C["BP"], ref_child(c,"children/8/id"), props={"Label":"対戦開始"}, sizingH="fill")

# Online create
s = screen(b, "08 オンライン・部屋を作る", 1350, Y)
c = body(b, s, [navtitle("オンライン対戦", back="対戦"), segmented(["部屋を作る","部屋に入る"],0),
    label("使用するデッキ"), deckrow("炎の軍勢",22,True,True), deckrow("氷結の守り",25,True),
    T("作成するとルームコードが表示されます。相手にコードを伝えてください。",13,"W3",MUTED,sizingH="fill"),
    F("sp",[],h=40,sizingH="fill"), slot("btn")], gap=14)
b.inst(C["BP"], ref_child(c,"children/7/id"), props={"Label":"部屋を作る"}, sizingH="fill")

# Waiting
s = screen(b, "09 対戦相手を待機中", 1800, Y, glow=GOLD)
c = body(b, s, [navtitle("オンライン対戦", back="キャンセル"),
    panel("code",[T("ルームコード",13,"W6",MUTED,textAlign="center",sizingH="fill"),
        row("boxes",[codebox("K"),codebox("7"),codebox("Q"),codebox("X")],gap=10,mainAlign="center"),
        T("相手にこのコードを伝えてください",13,"W3",MUTED,textAlign="center",sizingH="fill")],gap=16,pad=24,crossAlign="center"),
    F("wait",[F("spin",[E("track",72,72,x=0,y=0,stroke=SURF2,strokeWeight=5),
                        {"type":"ellipse","name":"arc","width":72,"height":72,"x":0,"y":0,"props":{"fills":[],"stroke":GOLD,"strokeWeight":5,"arcStart":0,"arcSweep":100}}],w=72,h=72),
              T("対戦相手を待っています…",15,"W3",TEXT)],layout="vertical",gap=16,crossAlign="center",sizingH="fill",sizingV="hug",padding=[20,0,20,0]),
    slot("btn")], gap=18)
b.inst(C["BP"], ref_child(c,"children/3/id"), props={"Label":"コードを共有"}, sizingH="fill")
b.inst(C["BS"], ref_child(c,"children/3/id"), props={"Label":"部屋を閉じる"}, sizingH="fill")

# Join
s = screen(b, "10 オンライン・部屋に入る", 2250, Y)
c = body(b, s, [navtitle("オンライン対戦", back="対戦"), segmented(["部屋を作る","部屋に入る"],1),
    label("ルームコード"), row("boxes",[codebox("K"),codebox("7"),codebox("",True),codebox("")],gap=10,mainAlign="center"),
    label("使用するデッキ"), deckrow("炎の軍勢",22,True,True), deckrow("氷結の守り",25,True),
    F("sp",[],h=10,sizingH="fill"), slot("btn")], gap=14)
b.inst(C["BP"], ref_child(c,"children/8/id"), props={"Label":"部屋に入る"}, sizingH="fill")
r = b.run("Inicio e partidas"); print(str(r)[:300])
