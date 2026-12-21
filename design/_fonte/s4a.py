from battle import *
b = Builder()
b.cmds.append({"command":"page.select","params":{"id":4}})
b.cmds.append({"command":"page.setBackground","params":{"id":4,"color":"#08070D"}})
b.create(T("4 · Batalha", 28, "W6", GOLD, family=MIN, x=0, y=-70))
r = base(b, "B01 バトル・自分のターン", 0, 0, hand_lift=0)
b.create(F("hint",[T("タップで召喚（コスト3）",12,"W6","#1A1408")],h=28,x=10,y=560,cornerRadius=14,padding=[0,12,0,12],fill=GOLD,layout="horizontal",crossAlign="center",sizingH="hug"), r["s"])
print(str(b.run("Batalha base"))[:200])
