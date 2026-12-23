import SwiftUI
import PhotosUI

enum CardFilter: Hashable { case all, monster, spell }

/// Tela 11: マイカード.
struct CardListView: View {
    @Environment(AppState.self) private var app
    @State private var cardWidth: CGFloat = 110
    @State private var cards: [Card] = []
    @State private var filter: CardFilter = .all
    @State private var loading = true
    @State private var error: String?
    @State private var creating = false

    private var filtered: [Card] {
        switch filter {
        case .all: cards
        case .monster: cards.filter(\.isMonster)
        case .spell: cards.filter(\.isSpell)
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ScreenTitle(title: "マイカード", subtitle: "\(cards.count)枚のカード", trailing: AnyView(addButton))
                ArcanaSegmented(options: [(.all, "すべて"), (.monster, "モンスター"), (.spell, "魔法")], selection: $filter)
                if let error { ErrorBanner(message: error) }
                if loading && cards.isEmpty {
                    ProgressView().tint(Theme.gold).frame(maxWidth: .infinity).padding(40)
                } else if filtered.isEmpty {
                    VStack(spacing: 12) {
                        Text("カードがまだありません").font(ArcanaFont.sans(14)).foregroundStyle(Theme.muted)
                        Button("カードを作る") { creating = true }.buttonStyle(.arcana(.secondary, height: 40, fullWidth: false))
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 40)
                } else {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3), spacing: 10) {
                        ForEach(filtered) { card in
                            NavigationLink(value: card) {
                                CardView(card: card, width: cardWidth)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { cardWidth = floor(($0 - 48 - 12) / 3) }
        .refreshable { await load() }
        .arcanaBackground()
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(for: Card.self) { CardDetailView(card: $0) }
        .sheet(isPresented: $creating) {
            NavigationStack { CardEditorView(existing: nil) }
        }
        .task(id: app.dataVersion) { await load() }
    }

    private var addButton: some View {
        Button { creating = true } label: {
            Icon(.plus, size: 18, color: Theme.onGold, lineWidth: 2.2)
                .frame(width: 40, height: 40)
                .background(Theme.gold, in: Circle())
        }
        .accessibilityLabel("カードを作成")
    }

    private func load() async {
        do {
            cards = try await app.api.cards()
            error = nil
        } catch {
            self.error = app.handle(error)
        }
        loading = false
    }
}

/// Tela 12: カード詳細.
struct CardDetailView: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State var card: Card
    @State private var editing = false
    @State private var confirmDelete = false
    @State private var message: String?
    @State private var error: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                ScreenTitle(title: "カード詳細", backLabel: "マイカード", onBack: { dismiss() })
                bigCard
                if let message { Text(message).font(ArcanaFont.sans(13)).foregroundStyle(Theme.heal) }
                if let error { ErrorBanner(message: error) }
                HStack(spacing: 10) {
                    Button("編集") { editing = true }.buttonStyle(.arcanaSecondary)
                    Button("複製") { Task { await duplicate() } }.buttonStyle(.arcanaSecondary)
                    Button("削除") { confirmDelete = true }.buttonStyle(.arcanaDanger)
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .arcanaBackground()
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $editing) {
            NavigationStack {
                CardEditorView(existing: card) { updated in card = updated }
            }
        }
        .confirmationDialog("「\(card.name)」を削除しますか？", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("削除する", role: .destructive) { Task { await delete() } }
        } message: {
            Text("デッキに入っている場合は、デッキからも外れます。")
        }
    }

    private var bigCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("\(card.cost)")
                    .font(ArcanaFont.number(20, weight: .heavy)).foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .background(card.paysWithMana ? Theme.manaBg : Theme.defense, in: Circle())
                    .overlay(Circle().strokeBorder(card.paysWithMana ? Theme.arcaneLight : Color(hex: 0xE5F0FF), lineWidth: 1.5))
                    .accessibilityLabel(card.paysWithMana ? "マナ \(card.cost)" : "コスト \(card.cost)")
                Spacer()
                Text(card.isMonster ? "モンスター・\(card.tier ?? 0)族" : "魔法")
                    .font(ArcanaFont.sans(14, weight: .semibold))
                    .foregroundStyle(card.isSpell ? Theme.arcaneLight : Theme.gold)
            }
            CardArt(card: card, runeSize: 120)
                .frame(height: 230)
                .clipShape(RoundedRectangle(cornerRadius: 8))
            Text(card.name).font(ArcanaFont.sans(24, weight: .semibold)).foregroundStyle(Theme.text)
            if card.isMonster {
                HStack(spacing: 10) {
                    statBox("攻撃力", card.attack ?? 0, Theme.attack)
                    statBox("防御力", card.defense ?? 0, Theme.defense)
                }
            } else {
                Text(card.effectDescription ?? "")
                    .font(ArcanaFont.sans(14)).foregroundStyle(Theme.text)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(14)
                    .background(Theme.statsBg, in: RoundedRectangle(cornerRadius: 3))
            }
        }
        .padding(16)
        .frame(width: 300)
        .background(card.isSpell ? Theme.cardBgSpell : Theme.cardBg, in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(card.isSpell ? Theme.arcane : Theme.gold, lineWidth: 2))
        .overlay(CornerMarks(length: 14, inset: 6).stroke(card.isSpell ? Theme.arcaneLight : Theme.gold, lineWidth: 1.4))
        .frame(maxWidth: .infinity)
    }

    private func statBox(_ label: String, _ value: Int, _ color: Color) -> some View {
        VStack(spacing: 2) {
            Text(label).font(ArcanaFont.sans(12, weight: .semibold)).foregroundStyle(Theme.muted)
            Text("\(value)").font(ArcanaFont.number(28, weight: .heavy)).foregroundStyle(color)
        }
        .frame(maxWidth: .infinity)
        .padding(16)
        .background(Theme.bg, in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.borderSoft, lineWidth: 1))
    }

    private func duplicate() async {
        do {
            let copy = try await app.api.duplicateCard(id: card.id)
            message = "「\(copy.name)」をコピーしました"
            app.dataChanged()
        } catch {
            self.error = app.handle(error)
        }
    }

    private func delete() async {
        do {
            try await app.api.deleteCard(id: card.id)
            app.dataChanged()
            dismiss()
        } catch {
            self.error = app.handle(error)
        }
    }
}

/// Telas 13 e 14: カードを作成（モンスター / 魔法）. Também usada para editar.
struct CardEditorView: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    let existing: Card?
    var onSaved: ((Card) -> Void)?

    @State private var input = CardInput()
    @State private var photo: PhotosPickerItem?
    @State private var imageData: Data?
    /// Imagem mostrada no ajuste de enquadramento (a nova escolhida ou a já salva).
    @State private var previewImage: UIImage?
    @State private var error: String?
    @State private var busy = false

    init(existing: Card?, onSaved: ((Card) -> Void)? = nil) {
        self.existing = existing
        self.onSaved = onSaved
        _input = State(initialValue: existing.map(CardInput.init(card:)) ?? CardInput())
    }

    private var rules: Rules { app.rules }
    private var tier: Int { input.tier ?? 200 }
    private var cost: Int {
        input.cardType == .monster ? rules.monsterCost(tier: tier) : rules.spellCost(target: input.effectTarget, action: input.effectAction)
    }
    private var statsOK: Bool { (input.attack ?? 0) + (input.defense ?? 0) == tier }
    private var checkTint: Color { input.cardType == .spell ? Theme.arcane : (statsOK ? Theme.heal : Theme.attack) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ScreenTitle(title: existing == nil ? "カードを作成" : "カードを編集", backLabel: "キャンセル", onBack: { dismiss() })

                ArcanaSegmented(options: [(CardType.monster, "モンスター"), (.spell, "魔法")], selection: $input.cardType,
                                accent: input.cardType == .spell ? Theme.arcane : Theme.gold)
                    .disabled(existing != nil)

                HStack(alignment: .center, spacing: 14) {
                    PhotosPicker(selection: $photo, matching: .images) {
                        ZStack {
                            if let ui = previewImage {
                                FocusedImage(image: Image(uiImage: ui), focus: input.focus)
                            } else {
                                VStack(spacing: 2) {
                                    Text("＋").font(ArcanaFont.sans(26)).foregroundStyle(Theme.gold)
                                    Text("画像").font(ArcanaFont.sans(11, weight: .semibold)).foregroundStyle(Theme.muted)
                                }
                            }
                        }
                        .frame(width: 84, height: 84)
                        .background(Theme.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.gold.opacity(0.53), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])))
                    }
                    .accessibilityLabel("画像を選ぶ")
                    ArcanaTextField(label: "カード名", text: $input.name, placeholder: input.cardType == .monster ? "蒼焔のドラゴン" : "雷刃の呪文")
                }

                if let previewImage {
                    ImageFocusEditor(image: previewImage, focus: $input.focus, spell: input.cardType == .spell)
                }

                if input.cardType == .monster { monsterFields } else { spellFields }

                HStack {
                    Text(input.cardType == .monster
                         ? (statsOK ? "合計 \(tier) = \(tier)族" : "合計 \((input.attack ?? 0) + (input.defense ?? 0)) / \(tier)族")
                         : rules.describe(target: input.effectTarget, action: input.effectAction, value: input.effectValue))
                        .font(ArcanaFont.sans(14, weight: .semibold))
                        .foregroundStyle(input.cardType == .monster ? (statsOK ? Theme.heal : Theme.attack) : Theme.text)
                    Spacer()
                    Text(input.cardType == .monster ? "召喚コスト \(cost)" : "発動マナ \(cost)")
                        .font(ArcanaFont.sans(14, weight: .semibold)).foregroundStyle(Theme.gold)
                }
                .padding(14)
                .background(checkTint.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(checkTint.opacity(0.33), lineWidth: 1))

                if let error { ErrorBanner(message: error) }

                Button {
                    Task { await save() }
                } label: {
                    if busy { ProgressView().tint(Theme.onGold) } else { Text("保存する") }
                }
                .buttonStyle(.arcanaPrimary)
                .disabled(busy || input.name.trimmingCharacters(in: .whitespaces).isEmpty || (input.cardType == .monster && !statsOK))
            }
            .padding(.horizontal, 24)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        .arcanaBackground()
        .toolbar(.hidden, for: .navigationBar)
        .onChange(of: photo) { _, item in
            Task {
                if let data = try? await item?.loadTransferable(type: Data.self),
                   let ui = UIImage(data: data) {
                    imageData = ui.jpegData(compressionQuality: 0.8)
                    previewImage = ui
                    input.focus = .center // imagem nova começa no centro, sem zoom (igual à Web)
                }
            }
        }
        .task {
            // Carta já salva com imagem: carrega para poder ajustar o enquadramento.
            guard previewImage == nil, let url = existing?.imageURL,
                  let (data, _) = try? await URLSession.shared.data(from: url) else { return }
            previewImage = UIImage(data: data)
        }
    }

    // MARK: Monstro

    private var monsterFields: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                SectionLabel("族（ATK + DEF の合計）")
                HStack(spacing: 8) {
                    ForEach(rules.card.tiers.sorted(), id: \.self) { t in
                        Chip(text: "\(t)", on: tier == t) {
                            input.tier = t
                            let atk = min(input.attack ?? t / 2, t)
                            input.attack = atk
                            input.defense = t - atk
                        }
                    }
                }
            }
            statSlider(label: "攻撃力 ATK", value: Binding(
                get: { Double(input.attack ?? 0) },
                set: { input.attack = Int($0); input.defense = tier - Int($0) }
            ), color: Theme.attack)
            statSlider(label: "防御力 DEF", value: Binding(
                get: { Double(input.defense ?? 0) },
                set: { input.defense = Int($0); input.attack = tier - Int($0) }
            ), color: Theme.defense)
        }
    }

    private func statSlider(label: String, value: Binding<Double>, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(label).font(ArcanaFont.sans(14, weight: .semibold)).foregroundStyle(Theme.text)
                Spacer()
                Text("\(Int(value.wrappedValue))").font(ArcanaFont.number(18, weight: .heavy)).foregroundStyle(color)
            }
            Slider(value: value, in: 0...Double(tier), step: 10).tint(color)
        }
    }

    // MARK: Magia

    private var spellFields: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                SectionLabel("対象")
                FlowLayout(spacing: 8) {
                    ForEach(Rules.targetOrder, id: \.self) { key in
                        Chip(text: rules.card.effectTargets[key] ?? key, on: input.effectTarget == key, accent: Theme.arcane) {
                            input.effectTarget = key
                            if (key == "enemy_player" || key == "self_player"), ["destroy", "atk_up", "atk_down"].contains(input.effectAction ?? "") {
                                input.effectAction = "damage"
                            }
                        }
                    }
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                SectionLabel("効果")
                FlowLayout(spacing: 8) {
                    ForEach(availableActions, id: \.self) { key in
                        Chip(text: shortAction(key), on: input.effectAction == key, accent: Theme.arcane) { input.effectAction = key }
                    }
                }
            }
            if rules.needsValue(input.effectAction) {
                HStack {
                    Text("数値").font(ArcanaFont.sans(13, weight: .semibold)).foregroundStyle(Theme.text)
                    Spacer()
                    Stepper(value: Binding(get: { input.effectValue ?? 100 }, set: { input.effectValue = $0 }),
                            in: 10...rules.card.maxEffectValue, step: 10) {
                        Text("\(input.effectValue ?? 100)").font(ArcanaFont.number(18, weight: .heavy)).foregroundStyle(Theme.arcaneLight)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                    .fixedSize()
                }
            }
        }
    }

    /// A HP do jogador só aceita dano e cura (como no game.rb).
    private var availableActions: [String] {
        let playerTarget = input.effectTarget == "enemy_player" || input.effectTarget == "self_player"
        return Rules.actionOrder.filter { !playerTarget || $0 == "damage" || $0 == "heal" }
    }

    private func shortAction(_ key: String) -> String {
        switch key {
        case "destroy": "破壊"
        case "damage": "ダメージ"
        case "heal": "回復"
        case "atk_up": "ATK上昇"
        case "atk_down": "ATK下降"
        default: key
        }
    }

    private func save() async {
        busy = true
        defer { busy = false }
        error = nil
        do {
            let saved = if let existing {
                try await app.api.updateCard(id: existing.id, input, image: imageData)
            } else {
                try await app.api.createCard(input, image: imageData)
            }
            app.dataChanged()
            onSaved?(saved)
            dismiss()
        } catch {
            self.error = app.handle(error)
        }
    }
}

/// Layout simples que quebra linha (para os chips).
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x + size.width > width, x > 0 { x = 0; y += rowHeight + spacing; rowHeight = 0 }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: width == .infinity ? x : width, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX, x > bounds.minX { x = bounds.minX; y += rowHeight + spacing; rowHeight = 0 }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}


/// Ajuste da parte da imagem que aparece na carta (image_focus): arrastar move
/// o ponto central e o controle muda o zoom. Mesma conta do formulário da Web.
struct ImageFocusEditor: View {
    let image: UIImage
    @Binding var focus: ImageFocus
    var spell = false

    @State private var dragStart: ImageFocus?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("絵をドラッグすると、映す位置を動かせます")
                .font(ArcanaFont.sans(12)).foregroundStyle(Theme.muted)
            GeometryReader { box in
                FocusedImage(image: Image(uiImage: image), focus: focus)
                    .contentShape(Rectangle())
                    .gesture(drag(in: box.size))
            }
            .aspectRatio(88.0 / 66.0, contentMode: .fit)
            .frame(maxWidth: 240)
            .background(spell ? Theme.artBgSpell : Theme.artBg)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder((spell ? Theme.arcane : Theme.gold).opacity(0.5), lineWidth: 1))
            .frame(maxWidth: .infinity)
            .accessibilityLabel("カード画像のプレビュー")

            HStack(spacing: 10) {
                Text("拡大").font(ArcanaFont.sans(13, weight: .semibold)).foregroundStyle(Theme.text)
                Slider(value: $focus.zoom, in: 1...ImageFocus.maxZoom, step: 0.05)
                    .tint(spell ? Theme.arcane : Theme.gold)
                    .accessibilityLabel("画像の拡大")
                Text(String(format: "%.1f倍", focus.zoom))
                    .font(ArcanaFont.number(13, weight: .semibold)).foregroundStyle(Theme.muted)
                    .frame(width: 44, alignment: .trailing)
            }
            Button("位置と拡大をリセット") { focus = .center }
                .font(ArcanaFont.sans(13, weight: .semibold))
                .foregroundStyle(Theme.gold)
                .disabled(focus == .center)
        }
        .padding(14)
        .background(Theme.surface.opacity(0.6), in: RoundedRectangle(cornerRadius: 8))
    }

    private func drag(in box: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 1)
            .onChanged { value in
                let start = dragStart ?? focus
                if dragStart == nil { dragStart = focus }
                let ratio = image.size.width / max(image.size.height, 1)
                // Tamanho do desenho cobrindo o quadro (com zoom): quanto % cada ponto move.
                let w = max(box.width, box.height * ratio) * start.zoom
                let h = max(box.height, box.width / ratio) * start.zoom
                let rx = max(w - box.width, box.width * 0.25)
                let ry = max(h - box.height, box.height * 0.25)
                // Arrastar o desenho para a direita = mostrar a esquerda = ponto vai para a esquerda.
                focus.x = min(max(start.x - value.translation.width / rx * 100, 0), 100)
                focus.y = min(max(start.y - value.translation.height / ry * 100, 0), 100)
            }
            .onEnded { _ in dragStart = nil }
    }
}
