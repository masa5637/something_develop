from kit import *
from icons import ICON, corners
import json, re
PAGES={3:"ios",4:"ios-b",3760:"web",3761:"web-b"}
F_=["name","type","characters","cornerRadius","fills","effects","width","height","fontSize","fontFamily","fontStyle","mainComponent"]
GLY={"✦":"雷","✚":"癒","✖":"滅","❋":"嵐"}
FEAT={"自分だけのカードを作る":"創","25枚のデッキを組む":"組","CPU・オンラインで対戦":"戦"}
PANEL_TITLES={"最近の対戦","マイデッキ","あなたの記録","バトルログ","デッキのルール","CPU対戦の準備","所持カード","カード詳細","攻撃の計算","防御の計算","プレビュー","カードを追加","ルームコード"}
HERO={"cta","form","card","code","summary","alert","detail"}
def isgold_grad(f):
    if f.get("type")!="gradient": return False
    for s in f.get("stops",[]):
        c=s["color"]
        if abs(c["r"]-0.94)<0.03 and abs(c["g"]-0.87)<0.03 and c["a"]>0.5: return True
    return False
def solid(n):
    f=(n.get("fills") or [])
    return f[0].get("color") if f and f[0].get("type")=="solid" else None

total=0
for pid,kind in PAGES.items():
    web = kind.startswith("web"); battle = kind.endswith("-b")
    doc = call("inspect_document", {"depth":1,"fields":["name","type"],"allPages":True})
    pg = next(p for p in doc["pages"] if p["id"]==pid)
    cmds=[{"command":"page.select","params":{"id":pid}}]
    S=lambda i,**p: cmds.append({"command":"node.set","params":{"ids":[i],"props":p}})
    dels=[]
    for top in pg["children"]:
        if top["type"]!="FRAME": continue
        root = call("get_node",{"id":top["id"],"depth":40,"fields":F_})
        S(root["id"], fills=[{"type":"linearGradient","stops":["#13101F","#0C0B12"],"from":[0,0],"to":[0,1]}])
        def walk(n, parent=None, in_inst=None, depth=0):
            t=n.get("type"); nm=n.get("name",""); ch=n.get("characters")
            if t=="INSTANCE" and in_inst is None: in_inst=n.get("mainComponent")
            # ---- textos (vale também dentro de instâncias: vira override) ----
            if t=="TEXT" and ch is not None:
                new=None
                if in_inst==82 and nm=="atk": new="ATK "+re.sub(r"\D","",ch)
                elif ch in GLY: new=GLY[ch]; S(n["id"],fontFamily=MIN,fontStyle="W6")
                elif ch=="⚔  対戦する": new="対戦する"
                elif ch in ("⚔","◎") and parent and parent.get("name")=="icon": new={"⚔":"対","◎":"機"}[ch]; S(n["id"],fontFamily=MIN,fontStyle="W6")
                elif ch in ("⚔","▣","☰") and in_inst is None and parent and parent.get("name") in ("cta","cards","decks"): dels.append(n["id"])
                elif ch=="◎": dels.append(n["id"])
                elif ch in ("✦","☰","⚔") and parent and parent.get("name") in FEAT: new=FEAT[parent["name"]]; S(n["id"],fontFamily=MIN,fontStyle="W6",fontSize=20)
                elif ch in ("＋","⇥") and parent and parent.get("name")=="i": new={"＋":"作","⇥":"入"}[ch]; S(n["id"],fontFamily=MIN,fontStyle="W6")
                elif ("⚔" in ch or "◆" in ch) and in_inst is not None: new=ch.replace("⚔ ","").replace("⚔","").replace("◆ ","").replace("◆","")
                if new is not None and new!=ch: S(n["id"],characters=new)
                if in_inst is None:
                    fam=n.get("fontFamily"); fs=n.get("fontSize"); st=n.get("fontStyle"); col=solid(n)
                    if nm=="title" or (fs==34 and fam==SANS): S(n["id"],fontFamily=MIN,fontStyle="W6",letterSpacing=1)
                    elif fs==13 and st=="W6" and col=="#9A8FB0": S(n["id"],fontSize=11,letterSpacing=2,fills=["#B3A473"])
                    elif ch in PANEL_TITLES and fam==SANS: S(n["id"],fontFamily=MIN,fontStyle="W6",letterSpacing=1)
            # ---- molduras (fora de instâncias) ----
            if t=="FRAME" and in_inst is None and depth>0:
                w,h,r=n.get("width",0),n.get("height",0),n.get("cornerRadius")
                if isinstance(r,(int,float)) and r>0:
                    circle = abs(w-h)<1 and r*2>=w-1
                    if not circle:
                        nr = 4 if (h<=48 and r>=h/2-1) else (8 if r>=16 else (5 if r>=10 else r))
                        if nr!=r: S(n["id"],cornerRadius=nr)
                fills=n.get("fills") or []
                if fills and isgold_grad(fills[0]): S(n["id"],fills=[GOLD])
                if not battle and n.get("effects"): S(n["id"],effects=[])
                if nm=="cta":
                    S(n["id"],fills=["#1A1626"],stroke=GOLD,strokeWeight=1.5,effects=[],cornerRadius=6)
                if nm in HERO and not battle and w>200:
                    cmds.append({"command":"node.create","params":{"type":"vector","name":"corners","parent":n["id"],"path":corners(w,h,12,5),"x":0,"y":0,"width":w,"height":h,
                                 "props":{"fills":[],"absolute":True,"stroke":GOLD+"99","strokeWeight":1.2}}})
            if t=="ELLIPSE" and nm=="glow" and depth==1: dels.append(n["id"])
            for c in n.get("children",[]) or []: walk(c, n, in_inst, depth+1)
        walk(root)
        # textos escuros do CTA viram dourados
        for c in find({"cta"}, root["id"]):
            cn = call("get_node",{"id":c,"depth":6,"fields":["name","type","characters","fills"]})
            def w2(n):
                if n.get("type")=="TEXT":
                    col=solid(n)
                    if col in ("#1A1408",): S(n["id"],fills=[GOLD2])
                    elif col in ("#3A2E10",): S(n["id"],fills=[MUTED])
                    elif n.get("characters")=="竜": S(n["id"],characters="戦",fills=[GOLD+"26"])
                    elif n.get("characters")=="›": S(n["id"],fills=[GOLD])
                if n.get("name")=="b1": S(n["id"],fills=[GOLD])
                if n.get("name")=="b2": S(n["id"],stroke=GOLD)
                for k in n.get("children",[]) or []: w2(k)
            w2(cn)
            for k in find({"CPU対戦"}, c): S(k, fills=["#1A1408"])
            for k in find({"オンライン対戦"}, c): S(k, fills=[GOLD])
    if dels: cmds.append({"command":"edit.delete","params":{"ids":dels}})
    r=batch(cmds, f"Sem cara de IA {kind}")
    total+=len(cmds); print(kind, len(cmds), "comandos", len(dels), "apagados")
