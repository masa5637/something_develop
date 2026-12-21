from kit import *
b = Builder()
b.cmds.append({"command":"page.select","params":{"id":4}})
W=[150,240,80,560,190]
def cell(t, w, color=TEXT, style="W3", size=13):
    return F("c",[T(t,size,style,color,width=w-16,lineHeight=19)],w=w,layout="vertical",padding=[0,8,0,8],sizingV="hug")
def trow(vals, head=False, alt=False):
    cols=[cell(v,W[i],GOLD if head else (TEXT if i<1 else MUTED if i in (1,2,4) else TEXT),"W6" if head or i==0 else "W3",13) for i,v in enumerate(vals)]
    return F("row",cols,layout="horizontal",sizingH="hug",sizingV="hug",padding=[12,0,12,0],**({"fill":"#1A1730"} if alt else {}),cornerRadius=8)
rows=[("Efeito","Quando acontece (dado do servidor)","Duração","Como fazer em SwiftUI","Vibração (Haptics)"),
("召喚 Invocar","last_event.type = summon","0,6 s","Coluna de luz (LinearGradient) e anéis com scaleEffect 0,6→1,4 e opacity 1→0. A carta entra no campo com .spring(response: 0,45, dampingFraction: 0,7).","impact .medium"),
("対象選択 Escolher alvo","Depois de select_attacker ou select_spell","contínuo","Anel tracejado vermelho girando (rotationEffect com repeatForever). Seta tracejada (Path) com dashPhase animado. O atacante sobe 12 pt com brilho dourado.","selectionChanged"),
("攻撃 Ataque","last_event.type = attack","0,7 s","O atacante avança até o alvo (offset, .easeIn 0,18 s) e volta com spring. Três cortes (Capsule com trim e opacity), explosão de partículas (Canvas) e tremor do alvo (keyframeAnimator, x ±6). O número de dano sobe 40 pt e some em 0,9 s.","impact .heavy"),
("防御 Defesa","attack em que a DEF absorve o golpe (dano = ATK − DEF, mínimo 0)","0,6 s","Escudo hexagonal (Path) com escala 0,8→1,05→1 e brilho azul, duas ondas saindo do impacto e o texto ガード. Mostrar a conta ATK − DEF por 1 s.","impact .rigid"),
("直接攻撃 Ataque direto","last_event.type = direct","0,8 s","Vinheta vermelha (innerShadow ou RadialGradient) pulsando e tela tremendo (offset). Na barra de HP, um pedaço branco “fantasma” encolhe 0,4 s depois do dano.","notification .error"),
("魔法 Magia","Depois de confirm_spell_target (log do feitiço)","0,9 s","Círculo mágico (Circle tracejado + Star) girando de 0° a 90°. Raio (Path) com brilho roxo. A carta aparece ampliada no centro (matchedGeometryEffect saindo da mão).","impact .soft ×2"),
("破壊 Destruição","Monstro sai do campo (HP ≤ 0 ou efeito destroy)","0,6 s","Fragmentos da carta com velocidade e rotação aleatórias (TimelineView + Canvas) e flash branco. O selo ＋コスト voa até as gemas do dono.","impact .heavy"),
("相手のターン Vez do adversário","poll: turn ≠ meu lado / cpu_step","contínuo","Faixa com 3 pontos (phaseAnimator), mão com opacity 0,6 e botões desativados. Cada jogada do adversário toca o efeito correspondente.","—"),
("勝利・敗北 Fim","status = finished e winner","1,2 s","Vitória: raios girando (rotationEffect, 20 s em loop) e título com scale 0,6→1 em spring. Derrota: .saturation(0) na batalha e linha de rachadura.","notification .success / .error")]
kids=[T("Efeitos de batalha para SwiftUI",28,"W6",GOLD,family=MIN),
      T("Todo efeito parte do campo last_event e do log que a API devolve, assim o app anima exatamente o que o servidor decidiu. Com “Reduzir movimento” ligado no iPhone, trocar tudo por um fade simples de 0,2 s.",14,"W3",MUTED,width=1180,lineHeight=21)]
kids.append(F("table",[trow(r_, head=(i==0), alt=(i%2==1)) for i,r_ in enumerate(rows)],layout="vertical",gap=2,sizingH="hug",sizingV="hug"))
b.create(F("Efeitos para SwiftUI",kids,x=0,y=2000,w=1300,layout="vertical",gap=18,padding=48,sizingV="hug",fill=BG,cornerRadius=24,stroke="#2A2540",strokeWeight=1))
print(str(b.run("Spec efeitos"))[:80])
