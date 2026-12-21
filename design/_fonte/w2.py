from wkit import *
b = Builder()
b.cmds.append({"command":"page.select","params":{"id":PW}})
b.cmds.append({"command":"page.setBackground","params":{"id":PW,"color":"#08070D"}})
Y=2160
b.create(T("Web 2 · Partidas", 32, "W6", GOLD, family=MIN, x=0, y=Y-80))

def mode(g,t,d,col,on=False):
    return F("mode "+t,[F("icon",[T(g,40,"W6","#FFFFFF")],w=88,h=88,cornerRadius=24,fills=[{"type":"linearGradient","stops":[col,"#2A2540"],"from":[0,0],"to":[1,1]}],layout="horizontal",mainAlign="center",crossAlign="center"),
        F("t",[T(t,24,"W6"),T(d,15,"W3",MUTED)],layout="vertical",gap=8,sizingH="fill",sizingV="hug"),T("›",34,"W3",GOLD)],
        layout="horizontal",gap=24,crossAlign="center",padding=28,sizingH="fill",sizingV="hug",cornerRadius=24,fill=SURF2 if on else SURF,stroke=col if on else col+"55",strokeWeight=2 if on else 1.5)
def deckpick(sel=0):
    return F("decks",[deckrow(n,c,ok,i==sel) for i,(n,c,ok) in enumerate([("炎の軍勢",22,True),("氷結の守り",25,True),("試作デッキ",9,False)])],layout="vertical",gap=10,sizingH="fill",sizingV="hug")

# W05 Lobby + CPU
s = wscreen(b, "W05 対戦・CPU対戦", 0, Y, nav="対戦")
wbody(b, s, [h1("対戦","対戦モードを選択してください"),
    row("cols",[F("left",[mode("◎","CPU対戦","難易度を選んでCPUと戦う",DEF,True),mode("⚔","オンライン対戦","部屋を作ってコードで友達を招待",ARC),
                    panel("rule",[T("デッキのルール",15,"W6",GOLD),T("25枚以内・モンスター5枚以上・魔法5枚以上・300族は2枚まで",14,"W3",MUTED)],gap=6,fill="#141226",pad=20)],layout="vertical",gap=16,sizingH="fill",sizingV="hug"),
                panel("setup",[T("CPU対戦の準備",20,"W6"),label("難易度"),segmented(["弱","中","強"],1),label("使用するデッキ"),deckpick(0),gbtn("対戦開始",w=None,h=54) | {}],w=480,sizingH="fixed",gap=14,pad=28)],gap=28,crossAlign="min")], gap=28)
# fix: botão ocupa a largura
b.cmds.append({"command":"node.set","params":{"ids":[],"props":{}}}) if False else None

# W06 Online create/join
s = wscreen(b, "W06 オンライン対戦", 1540, Y, nav="対戦", glow=ARC)
create = panel("create",[F("i",[T("＋",26,"W6",GOLD)],w=52,h=52,cornerRadius=16,fill=GOLD+"22",layout="horizontal",mainAlign="center",crossAlign="center"),
    T("部屋を作る",22,"W6"),T("作成するとルームコードが表示されます。相手にコードを伝えてください。",14,"W3",MUTED),label("使用するデッキ"),deckpick(0),gbtn("部屋を作る",h=54)],gap=14,pad=32,sizingH="fill")
join = panel("join",[F("i",[T("⇥",24,"W6",ARC)],w=52,h=52,cornerRadius=16,fill=ARC+"22",layout="horizontal",mainAlign="center",crossAlign="center"),
    T("部屋に入る",22,"W6"),T("相手から聞いた4文字のコードを入力してください。",14,"W3",MUTED),label("ルームコード"),
    row("boxes",[codebox("K"),codebox("7"),codebox("",True),codebox("")],gap=12),label("使用するデッキ"),deckpick(1),gbtn("部屋に入る",h=54,kind="secondary")],gap=14,pad=32,sizingH="fill")
wbody(b, s, [h1("オンライン対戦","オンライン対戦では、ルールを満たしたデッキだけ使えます",right=T("‹ 対戦モードに戻る",15,"W6",GOLD)), row("cols",[create,join],gap=28,crossAlign="min")], gap=24)

# W07 Waiting
s = wscreen(b, "W07 対戦相手を待機中", 3080, Y, nav="対戦", glow=GOLD)
c = b.create(F("card",[T("ルームコード",15,"W6",MUTED),
    row("boxes",[F("box "+ch,[T(ch,56,"W6",GOLD2,family=NUM)],w=104,h=124,cornerRadius=20,fill=SURF2,stroke=BORDER,strokeWeight=1.5,layout="horizontal",mainAlign="center",crossAlign="center") for ch in "K7QX"],gap=16,sizingH="hug"),
    T("相手にこのコードを伝えてください",15,"W3",MUTED),
    F("spin",[E("track",64,64,x=0,y=0,stroke=SURF2,strokeWeight=5),{"type":"ellipse","name":"arc","width":64,"height":64,"x":0,"y":0,"props":{"fills":[GOLD],"arcStart":-90,"arcSweep":260,"arcInner":0.86}}],w=64,h=64),
    T("対戦相手を待っています…",17,"W3",TEXT),
    row("btns",[gbtn("コードをコピー",w=220),gbtn("部屋を閉じる",w=220,kind="secondary")],gap=14,sizingH="hug")],
  w=640,x=400,y=170,layout="vertical",gap=22,crossAlign="center",padding=48,sizingV="hug",fill=SURF+"E6",cornerRadius=28,stroke=GOLD+"55",strokeWeight=1,
  effects=[{"type":"dropShadow","color":"#C9B87A30","offset":[0,20],"radius":60}]), s)
print(str(b.run("Web partidas"))[:100])
