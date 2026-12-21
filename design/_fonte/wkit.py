from kit import *
PW, PB = 3760, 3761
HDR = {"ホーム":3762,"対戦":3782,"マイカード":3802,"マイデッキ":3822}
WFC = 3843

def wscreen(b, name, x, y, nav="ホーム", glow=ARC, h=900):
    s = b.create(F(name, [
        E("glow", 1400, 700, x=20, y=-380, fills=[{"type":"radialGradient","stops":[glow+"40", glow+"00"]}]),
    ], w=1440, h=h, x=x, y=y, fills=[{"type":"linearGradient","stops":["#15122A","#0B0A12"],"from":[0,0],"to":[0,1]}], clip=True))
    if nav: b.inst(HDR[nav], s, 0, 0)
    return s

def wbody(b, s, children, x=120, y=112, w=1200, gap=24, **kw):
    p = dict(layout="vertical", gap=gap, sizingV="hug"); p.update(kw)
    return b.create(F("content", children, w=w, x=x, y=y, **p), s)

def h1(t, sub=None, right=None):
    kids=[F("t",[T(t,34,"W6",TEXT)] + ([T(sub,15,"W3",MUTED)] if sub else []),layout="vertical",gap=6,sizingH="fill",sizingV="hug")]
    if right: kids.append(right)
    return row("head",kids,mainAlign="spaceBetween")

def gbtn(t, w=None, h=48, kind="primary", size=16):
    st = {"primary":dict(fills=[{"type":"linearGradient","stops":[GOLD2,GOLD,"#A08A48"],"from":[0,0],"to":[1,1]}]),
          "secondary":dict(fill=SURF,stroke=GOLD,strokeWeight=1.5),
          "danger":dict(fill="#2A1518",stroke=ATK,strokeWeight=1.5),
          "ghost":dict(fill=SURF2)}[kind]
    col = {"primary":"#1A1408","secondary":GOLD,"danger":ATK,"ghost":TEXT}[kind]
    p = dict(h=h, cornerRadius=12, layout="horizontal", mainAlign="center", crossAlign="center", padding=[0,22,0,22]); p.update(st)
    if w: p["w"]=w
    else: p["sizingH"]="hug"
    return F("btn "+t,[T(t,size,"W6",col)],**p)
