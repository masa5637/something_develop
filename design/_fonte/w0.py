from kit import *
NAV=["ホーム","対戦","マイカード","マイデッキ"]
cmds=[{"command":"page.add","as":"pw","params":{"name":"Web"}},{"command":"page.add","as":"pb","params":{"name":"Web batalha"}},
      {"command":"page.select","params":{"id":2}}]
for a,act in enumerate(NAV):
    links=[]
    for l in NAV:
        on = l==act
        kids=[T(l,15,"W6",GOLD if on else MUTED)]
        kids.append(R("underline",28,3,fill=GOLD if on else "#00000000",cornerRadius=2))
        links.append(F("nav "+l,kids,layout="vertical",gap=6,crossAlign="center",sizingV="hug",sizingH="hug",padding=[9,0,0,0]))
    cmds.append({"command":"node.create","as":f"h{a}","params":{"type":"component","name":f"Page={act}","x":900,"y":400+a*110,"width":1440,"height":72,
      "props":{"fill":"#0B0A12F2","stroke":"#2A2540","strokeBottomWeight":1,"layout":"horizontal","crossAlign":"center","padding":[0,48,0,48],"gap":48},
      "children":[T("ARCANA",26,"W6",GOLD,family=MIN,letterSpacing=6),
        F("links",links,layout="horizontal",gap=36,sizingH="fill",sizingV="hug",crossAlign="center"),
        F("user",[F("avatar",[T("ア",16,"W6","#1A1408",family=MIN)],w=36,h=36,cornerRadius=18,fills=[{"type":"linearGradient","stops":[GOLD2,GOLD]}],layout="horizontal",mainAlign="center",crossAlign="center"),
                  T("アルカナ使い",14,"W6"),T("⚙",18,"W6",MUTED)],layout="horizontal",gap=12,crossAlign="center",sizingH="hug",sizingV="hug")]}})
cmds.append({"command":"component.combineVariants","as":"hset","params":{"ids":[{"$ref":f"h{a}"} for a in range(4)]}})
cmds.append({"command":"node.create","as":"wf","params":{"type":"component","name":"FieldCard/Web","x":900,"y":0,"width":104,"height":146,
  "props":{"fills":[{"type":"linearGradient","stops":["#2A2448","#17152A"],"from":[0,0],"to":[0,1]}],"stroke":GOLD,"strokeWeight":1.5,"cornerRadius":12,"clip":True,"layout":"vertical","padding":6,"gap":5,"crossAlign":"center"},
  "children":[F("art",[T("竜",34,"W6",GOLD2,family=MIN,name="glyph")],h=64,sizingH="fill",fills=[{"type":"radialGradient","stops":["#7A5AC0","#2A1F50"]}],cornerRadius=8,layout="horizontal",mainAlign="center",crossAlign="center"),
     T("蒼焔のドラゴン",11,"W6",TEXT,name="name"),
     row("stats",[T("⚔250",12,"Heavy","#F08A80",family=NUM,name="atk"),T("◆50",12,"Heavy","#8FBCEB",family=NUM,name="def")],gap=8,mainAlign="center"),
     F("hpbar",[R("hpfill",70,6,fill=HEAL,cornerRadius=3)],h=6,sizingH="fill",fill="#0F0E15",cornerRadius=3,clip=True),
     T("HP 300",10,"Bold","#BFE8D0",family=NUM,name="hp")]}})
r=batch(cmds,"Web componentes")
print("pages",r[0],r[1]); print("set",r[7]); print("wf",r[8]["id"], r[8]["children"])
