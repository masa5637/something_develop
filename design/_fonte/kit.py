"""Ajudantes para montar telas do ARCANA no FigCraft."""
import json, sys
sys.path.insert(0, "/Volumes/Developer 256GB/Projetos/arcana-design/_fonte")
from fc import batch, call

GOLD="#C9B87A"; GOLD2="#F0DFA0"; BG="#0F0E15"; SURF="#17152A"; SURF2="#1E1A3A"; BORDER="#3A3060"
ARC="#9A70E0"; ATK="#D4736A"; DEF="#6A9FD4"; HEAL="#5FBF8A"; TEXT="#E8E0D0"; MUTED="#9A8FB0"; DIM="#6B6080"
SANS="Hiragino Sans"; MIN="Hiragino Mincho ProN"; NUM="SF Pro Rounded"

def T(text, size=15, style="W3", color=TEXT, family=SANS, name=None, **props):
    pos = {k: props.pop(k) for k in ("x","y") if k in props}
    p = {"fontFamily": family, "fontStyle": style, "fontSize": size, "fill": color}; p.update(props)
    n = {"type": "text", "text": text, "props": p} | pos
    if name: n["name"] = name
    return n

def F(name, children=(), w=None, h=None, x=None, y=None, typ="frame", **props):
    base = {} if ("fill" in props or "fills" in props) else {"fills": []}
    n = {"type": typ, "name": name, "props": base | props, "children": list(children)}
    if w is not None: n["width"] = w
    if h is not None: n["height"] = h
    if x is not None: n["x"] = x
    if y is not None: n["y"] = y
    return n

def R(name, w, h, x=0, y=0, **props):
    return {"type": "rectangle", "name": name, "width": w, "height": h, "x": x, "y": y, "props": props}

def E(name, w, h, x=0, y=0, **props):
    if "fill" not in props: props.setdefault("fills", [])
    return {"type": "ellipse", "name": name, "width": w, "height": h, "x": x, "y": y, "props": props}

class Builder:
    def __init__(self): self.cmds = []; self.n = 0
    def create(self, node, parent=None, as_=None):
        params = dict(node)
        if parent is not None: params["parent"] = parent
        as_ = as_ or f"n{self.n}"; self.n += 1
        self.cmds.append({"command": "node.create", "as": as_, "params": params})
        return {"$ref": as_}
    def inst(self, comp, parent, x=None, y=None, props=None, **set_):
        as_ = f"i{self.n}"; self.n += 1
        p = {"component": comp, "parent": parent}
        if x is not None: p["x"] = x
        if y is not None: p["y"] = y
        self.cmds.append({"command": "instance.create", "as": as_, "params": p})
        ref = {"$ref": as_}
        if props: self.cmds.append({"command": "instance.setProperties", "params": {"ids": [ref], "properties": props}})
        if set_: self.cmds.append({"command": "node.set", "params": {"ids": [ref], "props": set_}})
        return ref
    def run(self, label="Batch"):
        r = batch(self.cmds, label); self.cmds = []; return r

def ref_child(ref, path):
    return {"$ref": ref["$ref"], "field": path}

C = dict(BP=52, BS=54, BD=56, TF=58, CM=62, CS=73, FC=82, TAB=169, SB=170, HI=179,
         TABV={"ホーム":89,"対戦":105,"カード":121,"デッキ":137,"設定":153})

def screen(b, name, x, y, tab=None, glow=ARC):
    s = b.create(F(name, [
        E("glow", 520, 420, x=-65, y=-200, fills=[{"type":"radialGradient","stops":[glow+"55", glow+"00"]}]),
    ], w=390, h=844, x=x, y=y, fills=[{"type":"linearGradient","stops":["#15122A","#0B0A12"],"from":[0,0],"to":[0,1]}], clip=True, cornerRadius=0))
    b.inst(C["SB"], s, 0, 0)
    if tab: b.inst(C["TABV"][tab], s, 0, 760)
    else: b.inst(C["HI"], s, 0, 810)
    return s

def body(b, s, children, y=54, pad=(8,24,24,24), gap=16, h=None):
    n = F("content", children, w=390, x=0, y=y, layout="vertical", padding=list(pad), gap=gap)
    if h: n["height"] = h
    else: n["props"]["sizingV"] = "hug"
    return b.create(n, s)

def navtitle(t, sub=None, back=None, action=None):
    row = []
    if back: row.append(T("‹ "+back, 17, "W3", GOLD, name="back"))
    kids = []
    if row: kids.append(F("navrow", row, layout="horizontal", sizingH="fill", sizingV="hug", mainAlign="spaceBetween"))
    head = [T(t, 30, "W6", TEXT, name="title")]
    if action: head.append(F("action", [T(action, 22, "W6", "#1A1408")], w=40, h=40, cornerRadius=20, fill=GOLD, layout="horizontal", mainAlign="center", crossAlign="center"))
    kids.append(F("titlerow", head, layout="horizontal", sizingH="fill", sizingV="hug", mainAlign="spaceBetween", crossAlign="center"))
    if sub: kids.append(T(sub, 14, "W3", MUTED, name="sub"))
    return F("nav", kids, layout="vertical", gap=6, sizingH="fill", sizingV="hug")

def chip(t, on=False, color=GOLD):
    return F("chip "+t, [T(t, 14, "W6", "#1A1408" if on else MUTED)], h=36, cornerRadius=18,
             layout="horizontal", mainAlign="center", crossAlign="center", padding=[0,16,0,16], sizingH="hug",
             **({"fill": color} if on else {"fill": SURF, "stroke": BORDER, "strokeWeight": 1}))

def segmented(items, on=0):
    kids = [F("seg "+t, [T(t, 14, "W6", "#1A1408" if i==on else MUTED)], h=36, cornerRadius=10, layout="horizontal",
              mainAlign="center", crossAlign="center", sizingH="fill", **({"fill": GOLD} if i==on else {}))
            for i, t in enumerate(items)]
    return F("segmented", kids, h=44, layout="horizontal", padding=4, gap=4, sizingH="fill", cornerRadius=14, fill=SURF, stroke=BORDER, strokeWeight=1)

def panel(name, children, gap=12, pad=16, **kw):
    p = dict(layout="vertical", gap=gap, padding=pad, sizingH="fill", sizingV="hug", cornerRadius=18, fill=SURF, stroke="#2A2540", strokeWeight=1)
    p.update(kw)
    return F(name, children, **p)

def row(name, children, gap=12, **kw):
    p = dict(layout="horizontal", gap=gap, crossAlign="center", sizingH="fill", sizingV="hug"); p.update(kw)
    return F(name, children, **p)

def slot(name, **kw):
    p = dict(layout="vertical", gap=12, sizingH="fill", sizingV="hug"); p.update(kw)
    return F(name, [], **p)

def label(t):
    return T(t, 13, "W6", MUTED)

def deckrow(name, count, ok=True, sel=False):
    badge = F("badge",[T("バトル可" if ok else "条件未達",11,"W6",HEAL if ok else ATK)],h=24,cornerRadius=12,padding=[0,10,0,10],layout="horizontal",crossAlign="center",fill=(HEAL if ok else ATK)+"22")
    radio = F("radio",[E("dot",10,10,x=6,y=6,fill=GOLD)] if sel else [],w=22,h=22,cornerRadius=11,stroke=GOLD if sel else DIM,strokeWeight=2)
    return F("deck "+name,[radio,F("txt",[T(name,16,"W6",TEXT if ok else DIM),T(f"{count} / 25枚",12,"W3",MUTED)],layout="vertical",gap=3,sizingH="fill",sizingV="hug"),badge],
             layout="horizontal",gap=12,crossAlign="center",padding=[14,16,14,16],sizingH="fill",sizingV="hug",cornerRadius=14,
             fill=SURF2 if sel else SURF,stroke=GOLD if sel else "#2A2540",strokeWeight=1.5 if sel else 1)

def codebox(ch, on=False):
    return F("box "+ch,[T(ch,34,"W6",GOLD2,family=NUM)],w=64,h=76,cornerRadius=14,layout="horizontal",mainAlign="center",crossAlign="center",
             fill=SURF2,stroke=GOLD if on else BORDER,strokeWeight=2 if on else 1)

def find(names, root=None):
    """ids de camadas com esses nomes na página atual (ou dentro de root)"""
    if root is None:
        doc = call("inspect_document", {"depth": 30, "outline": True})
        pg = next(p for p in doc["pages"] if p.get("children") is not None)
        nodes = pg["children"]
    else:
        nodes = [call("get_node", {"id": root, "depth": 30, "outline": True})]
    out = []
    def walk(n):
        if n.get("name") in names: out.append(n["id"])
        for c in n.get("children", []) or []: walk(c)
    for n in nodes: walk(n)
    return out
