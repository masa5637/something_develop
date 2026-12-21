from kit import *
b = Builder()
b.cmds.append({"command":"page.select","params":{"id":3}})

def sec(t, y):
    b.create(T(t, 28, "W6", GOLD, family=MIN, x=0, y=y-70))

sec("1 · Entrada e conta", 0)
# A01 Splash
s = screen(b, "01 スプラッシュ", 0, 0, glow=GOLD)
b.create(F("circle", [
    E("ring1", 260, 260, x=0, y=0, stroke=GOLD+"88", strokeWeight=1.5),
    E("ring2", 210, 210, x=25, y=25, stroke=ARC+"AA", strokeWeight=1, dashes=[4,6]),
    {"type":"star","name":"sigil","width":150,"height":150,"x":55,"y":55,"props":{"fills":[],"stroke":GOLD+"66","strokeWeight":1.2,"pointCount":6,"innerRadius":0.5}},
], w=260, h=260, x=65, y=250), s)
b.create(T("ARCANA", 52, "W6", GOLD2, family=MIN, letterSpacing=12, x=0, y=344, width=390, textAlign="center", textAutoResize="height"), s)
b.create(T("カードを創り、デッキを組み、召喚師と戦え", 14, "W3", MUTED, x=0, y=556, width=390, textAlign="center", textAutoResize="height"), s)
b.create(F("loader", [R("track",160,4,x=0,y=0,fill=SURF2,cornerRadius=2), R("fill",96,4,x=0,y=0,fills=[{"type":"linearGradient","stops":[ARC,GOLD]}],cornerRadius=2)], w=160, h=4, x=115, y=700), s)

# A02 Login
s = screen(b, "02 ログイン", 450, 0)
c = body(b, s, [
    F("spacer",[],h=40,sizingH="fill"),
    T("ARCANA", 34, "W6", GOLD, family=MIN, letterSpacing=8),
    navtitle("ログイン", "おかえりなさい、召喚師"),
    slot("fields", gap=16),
    slot("buttons", gap=12),
    T("パスワードをお忘れの方", 14, "W3", GOLD, textAlign="center", sizingH="fill"),
], gap=20)
b.inst(C["TF"], ref_child(c,"children/3/id"), props={"Label":"メールアドレス","Value":"summoner@example.com"}, sizingH="fill")
b.inst(C["TF"], ref_child(c,"children/3/id"), props={"Label":"パスワード","Value":"••••••••"}, sizingH="fill")
b.inst(C["BP"], ref_child(c,"children/4/id"), props={"Label":"ログイン"}, sizingH="fill")
b.inst(C["BS"], ref_child(c,"children/4/id"), props={"Label":"新規登録はこちら"}, sizingH="fill")

# A03 Signup
s = screen(b, "03 新規登録", 900, 0)
c = body(b, s, [
    navtitle("新規登録", "召喚師として登録しましょう", back="ログイン"),
    slot("fields", gap=14),
    slot("buttons"),
    T("登録すると利用規約とプライバシーポリシーに同意したものとみなされます。", 12, "W3", DIM, sizingH="fill", textAlign="center"),
], gap=22)
for lab,val in [("ユーザー名","アルカナ使い"),("メールアドレス","summoner@example.com"),("パスワード","••••••••"),("パスワード（確認）","••••••••")]:
    b.inst(C["TF"], ref_child(c,"children/1/id"), props={"Label":lab,"Value":val}, sizingH="fill")
b.inst(C["BP"], ref_child(c,"children/2/id"), props={"Label":"登録する"}, sizingH="fill")

# F01 Settings
s = screen(b, "04 設定", 1350, 0, tab="設定")
c = body(b, s, [
    navtitle("設定"),
    panel("account", [
        row("me", [F("avatar",[T("ア",22,"W6","#1A1408",family=MIN)],w=52,h=52,cornerRadius=26,fills=[{"type":"linearGradient","stops":[GOLD2,GOLD]}],layout="horizontal",mainAlign="center",crossAlign="center"),
                   F("who",[T("アルカナ使い",17,"W6"),T("summoner@example.com",13,"W3",MUTED)],layout="vertical",gap=4,sizingV="hug",sizingH="fill")]),
    ]),
    panel("prefs", [
        row("r1",[T("効果音",16),T("オン",15,"W6",GOLD)],mainAlign="spaceBetween"),
        R("d1",342,1,fill="#2A2540") | {"props":{"fill":"#2A2540","sizingH":"fill"}},
        row("r2",[T("振動（ハプティクス）",16),T("オン",15,"W6",GOLD)],mainAlign="spaceBetween"),
        R("d2",342,1,fill="#2A2540") | {"props":{"fill":"#2A2540","sizingH":"fill"}},
        row("r3",[T("アニメーション",16),T("標準",15,"W6",GOLD)],mainAlign="spaceBetween"),
    ], gap=14),
    panel("legal", [
        row("l1",[T("利用規約",16),T("›",18,"W3",DIM)],mainAlign="spaceBetween"),
        row("l2",[T("プライバシーポリシー",16),T("›",18,"W3",DIM)],mainAlign="spaceBetween"),
        row("l3",[T("バージョン",16),T("1.0.0",15,"W3",DIM)],mainAlign="spaceBetween"),
    ], gap=14),
    slot("buttons"),
], gap=18)
b.inst(C["BS"], ref_child(c,"children/4/id"), props={"Label":"ログアウト"}, sizingH="fill")
b.inst(C["BD"], ref_child(c,"children/4/id"), props={"Label":"アカウントを削除"}, sizingH="fill")

print(b.run("Entrada e conta"))
