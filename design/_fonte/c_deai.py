from kit import *
from icons import *
cmds=[{"command":"page.select","params":{"id":2}}]
S=lambda ids,**p: cmds.append({"command":"node.set","params":{"ids":ids if isinstance(ids,list) else [ids],"props":p}})
def V(parent, name, path, x=0, y=0, w=None, h=None, index=None, **props):
    p={"type":"vector","name":name,"parent":parent,"path":path,"x":x,"y":y,"props":{"fills":[],"absolute":True}|props}
    if w: p["width"]=w
    if h: p["height"]=h
    if index is not None: p["index"]=index
    cmds.append({"command":"node.create","params":p})
def VI(parent, name, path, index, **props):  # ícone dentro de auto layout (não absoluto)
    cmds.append({"command":"node.create","params":{"type":"vector","name":name,"parent":parent,"path":path,"index":index,"props":{"fills":[]}|props}})

INK="#8E7A3E"
# ---------- Botões: placa sólida, cantos retos, sem brilho ----------
S(52, fills=[GOLD], effects=[], cornerRadius=4, stroke="#E8D9A0", strokeWeight=1, strokeAlign="inside")
S(52, strokeBottomWeight=3)  # a borda de baixo mais grossa dá cara de botão de jogo
S(53, letterSpacing=1.5, fontFamily=MIN, fontStyle="W6")
S(54, fills=["#00000000"], cornerRadius=4, stroke=GOLD+"AA", strokeWeight=1)
S(55, letterSpacing=1.5, fontFamily=MIN, fontStyle="W6")
S(56, fills=["#00000000"], cornerRadius=4, stroke=ATK+"AA", strokeWeight=1)
S(57, letterSpacing=1.5, fontFamily=MIN, fontStyle="W6")
S(60, cornerRadius=4, fills=["#110F1A"], stroke="#3A3060", strokeWeight=1)
S(59, letterSpacing=1)
S(58, gap=6)

# ---------- Carta de monstro (62) ----------
S(62, fills=["#1A1626"], stroke=INK, strokeWeight=2, cornerRadius=6, padding=6, gap=4)
cmds.append({"command":"node.create","params":{"type":"rectangle","name":"frame","parent":62,"index":0,"x":3,"y":3,"width":104,"height":150,"props":{"fills":[],"absolute":True,"stroke":GOLD+"55","strokeWeight":1,"cornerRadius":4}}})
V(62,"corners",corners(110,156),0,0,110,156,index=1,stroke=GOLD,strokeWeight=1.2)
S(64, cornerRadius=3, fills=["#22344F"], stroke="#8FBCEB", strokeWeight=1)
S(66, fontFamily=MIN, fontStyle="W6", letterSpacing=1, fills=[GOLD+"CC"])
S(67, fills=["#2A2140"], cornerRadius=2, stroke=GOLD+"44", strokeWeight=1, clip=True)
V(67,"hatch",hatch(98,66),0,0,index=0,stroke="#FFFFFF0F",strokeWeight=1)
S(68, effects=[])
S(69, fontFamily=MIN, fontStyle="W6", fontSize=11)
S(70, fills=["#0E0C15"], cornerRadius=2, stroke="#3A3060", strokeWeight=1, mainAlign="center", gap=3)
VI(70,"sword",SWORD,0,stroke=ATK,strokeWeight=1.6,strokeCap="round")
cmds.append({"command":"node.create","params":{"type":"frame","name":"sp","parent":70,"index":2,"width":8,"height":4,"props":{"fills":[]}}})
VI(70,"shield",SHIELD,3,fills=[DEF])

# ---------- Carta de magia (73) ----------
S(73, fills=["#1C1428"], stroke="#5E3F8E", strokeWeight=2, cornerRadius=6, padding=6, gap=4)
cmds.append({"command":"node.create","params":{"type":"rectangle","name":"frame","parent":73,"index":0,"x":3,"y":3,"width":104,"height":150,"props":{"fills":[],"absolute":True,"stroke":ARC+"66","strokeWeight":1,"cornerRadius":4}}})
V(73,"corners",corners(110,156),0,0,110,156,index=1,stroke="#C9A8FF",strokeWeight=1.2)
S(75, cornerRadius=3, fills=["#22344F"], stroke="#8FBCEB", strokeWeight=1)
S(77, fontFamily=MIN, fontStyle="W6", letterSpacing=1)
S(78, fills=["#2C1D48"], cornerRadius=2, stroke=ARC+"55", strokeWeight=1, clip=True)
V(78,"hatch",hatch(98,58),0,0,index=0,stroke="#FFFFFF0F",strokeWeight=1)
S(79, characters="雷", fontFamily=MIN, fontStyle="W6", fontSize=30, fills=["#E8DAFF"])
S(80, fontFamily=MIN, fontStyle="W6", fontSize=11)

# ---------- Carta de campo iOS (82) ----------
S(82, fills=["#1A1626"], stroke=INK, strokeWeight=2, cornerRadius=5)
cmds.append({"command":"node.create","params":{"type":"rectangle","name":"frame","parent":82,"index":0,"x":2.5,"y":2.5,"width":59,"height":85,"props":{"fills":[],"absolute":True,"stroke":GOLD+"55","strokeWeight":1,"cornerRadius":3}}})
S(83, fills=["#2A2140"], cornerRadius=2, clip=True)
V(83,"hatch",hatch(56,40,5),0,0,index=0,stroke="#FFFFFF0F",strokeWeight=1)
S(85, fontSize=11)
S(86, cornerRadius=1); S(87, cornerRadius=1)

# ---------- Carta de campo web (3843) ----------
S(3843, fills=["#1A1626"], stroke=INK, strokeWeight=2, cornerRadius=6)
cmds.append({"command":"node.create","params":{"type":"rectangle","name":"frame","parent":3843,"index":0,"x":3,"y":3,"width":98,"height":140,"props":{"fills":[],"absolute":True,"stroke":GOLD+"55","strokeWeight":1,"cornerRadius":4}}})
V(3843,"corners",corners(104,146),0,0,104,146,index=1,stroke=GOLD,strokeWeight=1.2)
S(3844, fills=["#2A2140"], cornerRadius=2, clip=True, stroke=GOLD+"44", strokeWeight=1)
V(3844,"hatch",hatch(92,64),0,0,index=0,stroke="#FFFFFF0F",strokeWeight=1)
S(3846, fontFamily=MIN, fontStyle="W6")
S(3847, gap=3)
VI(3847,"sword",SWORD,0,stroke=ATK,strokeWeight=1.6,strokeCap="round")
cmds.append({"command":"node.create","params":{"type":"frame","name":"sp","parent":3847,"index":2,"width":6,"height":4,"props":{"fills":[]}}})
VI(3847,"shield",SHIELD,3,fills=[DEF])
S(3850, cornerRadius=1); S(3851, cornerRadius=1)
print(batch(cmds,"Componentes sem cara de IA")[-3:])
