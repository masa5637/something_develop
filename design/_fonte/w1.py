from wkit import *
b = Builder()
b.cmds.append({"command":"page.select","params":{"id":PW}})
b.cmds.append({"command":"page.setBackground","params":{"id":PW,"color":"#08070D"}})
b.cmds.append({"command":"page.setBackground","params":{"id":PB,"color":"#08070D"}})
def sec(t, y): b.create(T(t, 32, "W6", GOLD, family=MIN, x=0, y=y-80))
sec("Web 1 · Entrada, home e conta", 0)

def authpage(name, x, title, sub, fields, btn, link):
    s = wscreen(b, name, x, 0, nav=None, glow=GOLD)
    b.create(F("art",[
        F("circle",[E("ring1",360,360,x=0,y=0,stroke=GOLD+"88",strokeWeight=1.5),E("ring2",300,300,x=30,y=30,stroke=ARC+"AA",strokeWeight=1,dashes=[4,6]),
            {"type":"star","name":"sigil","width":210,"height":210,"x":75,"y":75,"props":{"fills":[],"stroke":GOLD+"66","strokeWeight":1.2,"pointCount":6,"innerRadius":0.5}}],w=360,h=360,x=180,y=170),
        T("ARCANA",72,"W6",GOLD2,family=MIN,letterSpacing=16,x=0,y=305,width=720,textAlign="center",textAutoResize="height"),
        T("カードを創り、デッキを組み、召喚師と戦え",18,"W3",MUTED,x=0,y=580,width=720,textAlign="center",textAutoResize="height"),
        F("feats",[row(t,[T(g,18,"W6",GOLD),T(t,15,"W3",TEXT)],gap=10,sizingH="hug") for g,t in [("✦","自分だけのカードを作る"),("☰","25枚のデッキを組む"),("⚔","CPU・オンラインで対戦")]],
          layout="horizontal",gap=36,x=0,y=650,w=720,mainAlign="center",sizingV="hug")],
      w=720,h=900,x=0,y=0,fill="#0B0A1266",stroke="#2A2540",strokeRightWeight=1), s)
    c = b.create(F("form",[T(title,34,"W6"),T(sub,15,"W3",MUTED),slot("fields",gap=16),slot("btn",gap=12),T(link,14,"W3",GOLD,textAlign="center",sizingH="fill")],
        w=440,x=860,y=0,layout="vertical",gap=20,sizingV="hug",padding=40,fill=SURF+"E6",cornerRadius=24,stroke="#2A2540",strokeWeight=1,
        effects=[{"type":"dropShadow","color":"#00000080","offset":[0,20],"radius":60}]), s)
    for lab,val in fields: b.inst(C["TF"], ref_child(c,"children/2/id"), props={"Label":lab,"Value":val}, sizingH="fill")
    b.inst(C["BP"], ref_child(c,"children/3/id"), props={"Label":btn}, sizingH="fill")
    return c
c1 = authpage("W01 ログイン", 0, "ログイン", "おかえりなさい、召喚師", [("メールアドレス","summoner@example.com"),("パスワード","••••••••")], "ログイン", "アカウントをお持ちでない方は 新規登録")
b.cmds.append({"command":"node.set","params":{"ids":[c1],"props":{"y":250}}})
c2 = authpage("W02 新規登録", 1540, "新規登録", "召喚師として登録しましょう", [("ユーザー名","アルカナ使い"),("メールアドレス","summoner@example.com"),("パスワード","••••••••"),("パスワード（確認）","••••••••")], "登録する", "すでにアカウントをお持ちの方は ログイン")
b.cmds.append({"command":"node.set","params":{"ids":[c2],"props":{"y":130}}})

# W03 Home
Y=1080
sec("", Y)
s = wscreen(b, "W03 ホーム", 0, Y, nav="ホーム", glow=GOLD)
stat = lambda n,l,col: F("stat "+l,[T(n,30,"Heavy",col,family=NUM),T(l,13,"W3",MUTED)],layout="vertical",gap=2,sizingH="fill",sizingV="hug",crossAlign="center")
cta = F("cta",[F("t",[T("⚔  対戦する",40,"W6","#1A1408"),T("CPUと腕試し、またはルームコードで友達と対戦",15,"W3","#3A2E10"),
        row("b",[F("b1",[T("CPU対戦",15,"W6",GOLD2)],h=44,cornerRadius=12,fill="#1A1408",padding=[0,22,0,22],layout="horizontal",crossAlign="center",sizingH="hug"),
                 F("b2",[T("オンライン対戦",15,"W6","#1A1408")],h=44,cornerRadius=12,stroke="#1A1408",strokeWeight=1.5,padding=[0,22,0,22],layout="horizontal",crossAlign="center",sizingH="hug")],gap=12,sizingH="hug")],
        layout="vertical",gap=14,sizingH="fill",sizingV="hug"),
      F("sig",[T("竜",110,"W6","#1A140855",family=MIN)],w=160,h=160,layout="horizontal",mainAlign="center",crossAlign="center")],
    layout="horizontal",crossAlign="center",padding=[36,40,36,40],sizingH="fill",sizingV="hug",cornerRadius=28,
    fills=[{"type":"linearGradient","stops":[GOLD2,GOLD,"#8E7A3E"],"from":[0,0],"to":[1,1]}],effects=[{"type":"dropShadow","color":"#C9B87A40","offset":[0,16],"radius":48}])
resume = panel("resume",[row("r",[F("t",[T("対戦中のゲームがあります",16,"W6"),T("CPU対戦（中）・ターン 6",13,"W3",MUTED)],layout="vertical",gap=4,sizingH="fill",sizingV="hug"),gbtn("再開する",h=40,size=14)])],fill="#221B40",stroke=ARC+"88",pad=20)
recent = panel("recent",[T("最近の対戦",18,"W6")]+[row("g",[F("w",[T(r_,12,"W6",col)],h=24,cornerRadius=12,padding=[0,10,0,10],fill=col+"22",layout="horizontal",crossAlign="center"),T(t,15,"W3",TEXT,sizingH="fill"),T(d,13,"W3",DIM)])
    for r_,col,t,d in [("勝利",HEAL,"CPU対戦（強）","12/20"),("敗北",ATK,"オンライン vs ルナ","12/19"),("勝利",HEAL,"CPU対戦（中）","12/18")]],gap=16,pad=24)
decks = panel("decks",[row("h",[T("マイデッキ",18,"W6",sizingH="fill"),T("すべて見る ›",14,"W6",GOLD)])]+[row("d",[T(n,15,"W6",TEXT if ok else DIM,sizingH="fill"),T(f"{c}/25",13,"W3",MUTED),
    F("bd",[T("バトル可" if ok else "条件未達",11,"W6",HEAL if ok else ATK)],h=24,cornerRadius=12,padding=[0,10,0,10],fill=(HEAL if ok else ATK)+"22",layout="horizontal",crossAlign="center")])
    for n,c,ok in [("炎の軍勢",22,True),("氷結の守り",25,True),("試作デッキ",9,False)]],gap=16,pad=24)
wbody(b, s, [
    h1("ようこそ、アルカナ使い", "今日はどのデッキで戦いますか？"),
    row("top",[F("left",[cta,resume],layout="vertical",gap=20,sizingH="fill",sizingV="hug"),
               panel("stats",[T("あなたの記録",16,"W6"),row("s1",[stat("18","カード",GOLD2),stat("3","デッキ",GOLD2)]),row("s2",[stat("12","勝利",HEAL),stat("5","敗北",ATK)])],w=340,sizingH="fixed",gap=18,pad=24)],gap=24,crossAlign="min"),
    row("bottom",[recent,decks],gap=24,crossAlign="min")], gap=28)

# W04 Settings
s = wscreen(b, "W04 設定", 1540, Y, nav="ホーム")
c = wbody(b, s, [h1("設定"),
    panel("account",[row("me",[F("avatar",[T("ア",26,"W6","#1A1408",family=MIN)],w=64,h=64,cornerRadius=32,fills=[{"type":"linearGradient","stops":[GOLD2,GOLD]}],layout="horizontal",mainAlign="center",crossAlign="center"),
        F("who",[T("アルカナ使い",20,"W6"),T("summoner@example.com",14,"W3",MUTED)],layout="vertical",gap=4,sizingH="fill",sizingV="hug"),gbtn("プロフィールを編集",h=40,kind="secondary",size=14)],gap=16)],pad=24),
    panel("prefs",[row("r1",[T("効果音",16,sizingH="fill"),T("オン",15,"W6",GOLD)]),row("r2",[T("アニメーション",16,sizingH="fill"),T("標準",15,"W6",GOLD)]),row("r3",[T("利用規約・プライバシーポリシー",16,sizingH="fill"),T("›",18,"W3",DIM)])],gap=18,pad=24),
    row("btns",[gbtn("ログアウト",w=220,kind="secondary"),gbtn("アカウントを削除",w=220,kind="danger")],gap=14,sizingH="hug")], x=360, w=720, gap=20)
print(str(b.run("Web entrada"))[:100])
