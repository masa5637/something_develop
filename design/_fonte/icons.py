# Ícones próprios do ARCANA (traço 1,6, caixa 22×22)
ICON = {
 "home":   "M3 10.5 L11 3.5 L19 10.5 M5.5 9 V19 H16.5 V9 M9.5 19 V13.5 H12.5 V19",
 "battle": "M4 4 L15.5 15.5 M18 4 L6.5 15.5 M4 4 H8 M4 4 V8 M18 4 H14 M18 4 V8 M3 15.5 L6.5 19 M19 15.5 L15.5 19",
 "cards":  "M5 6 H14 V19.5 H5 Z M8 3.5 H17.5 V17",
 "deck":   "M3.5 7.5 L11 4 L18.5 7.5 L11 11 Z M3.5 11.5 L11 15 L18.5 11.5 M3.5 15.5 L11 19 L18.5 15.5",
 "config": "M3.5 6.5 H18.5 M3.5 11 H18.5 M3.5 15.5 H18.5 M8 4.5 V8.5 M14.5 9 V13 M7 13.5 V17.5",
 "target": "M11 2 V7 M11 15 V20 M2 11 H7 M15 11 H20 M11 5.5 A5.5 5.5 0 1 1 10.99 5.5",
}
SWORD = "M10.5 1.5 L4.5 7.5 M3 6 L6 9 M1.5 10.5 L3.8 8.2"
SHIELD = "M6 1 L10.5 2.8 C10.5 6.8 8.6 9.6 6 11 C3.4 9.6 1.5 6.8 1.5 2.8 Z"
def hatch(w, h, step=6):
    p=[]; k=-h
    while k < w:
        p.append(f"M{k} {h} L{k+h} 0"); k+=step
    return " ".join(p)
def corners(w, h, a=8, m=3):
    return (f"M{m} {m+a} V{m} H{m+a} M{w-m-a} {m} H{w-m} V{m+a} "
            f"M{w-m} {h-m-a} V{h-m} H{w-m-a} M{m+a} {h-m} H{m} V{h-m-a}")
