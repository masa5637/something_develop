import SwiftUI
import PhotosUI

enum CardFilter: Hashable { case all, monster, spell }

/// Tela 11: マイカード.
struct CardListView: View {
    @Environment(AppState.self) private var app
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
                    .padding(.top, 12)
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
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 12) {
                        ForEach(filtered) { card in
                            NavigationLink(value: card) {
                                CardView(card: card, width: 106)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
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
                .frame(width: 36, height: 36)
                .background(Theme.gold, in: RoundedRectangle(cornerRadius: Theme.radiusButton))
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
                    .padding(.top, 12)
                bigCard
                if let message { Text(message).font(ArcanaFont.sans(13)).foregroundStyle(Theme.heal) }
                if let error { ErrorBanner(message: error) }
                HStack(spacing: 10) {
                    Button("編集") { editing = true }.buttonStyle(.arcana(.secondary, height: 44))
                    Button("複製") { Task { await duplicate() } }.buttonStyle(.arcana(.secondary, height: 44))
                    Button("削除") { confirmDelete = true }.buttonStyle(.arcana(.danger, height: 44))
                }
            }
            .padding(.horizontal, 20)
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
        VStack(spacing: 14) {
            HStack {
                CostBadge(cost: card.cost, size: 30)
                Spacer()
                Text(card.isMonster ? "モンスター · \(card.tier ?? 0)族" : "魔法")
                    .font(ArcanaFont.serif(13)).tracking(1)
                    .foregroundStyle(card.isSpell ? Theme.arcaneLight : Theme.gold)
            }
            CardArt(card: card, runeSize: 96).frame(height: 200)
            Text(card.name).font(ArcanaFont.serif(22)).foregroundStyle(Theme.text)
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
        .cardFrame(spell: card.isSpell, cornerLength: 14)
        .padding(.horizontal, 8)
    }

    private func statBox(_ label: String, _ value: Int, _ color: Color) -> some View {
        VStack(spacing: 4) {
            Text(label).font(ArcanaFont.sans(10, weight: .semibold)).tracking(1).foregroundStyle(Theme.muted)
            Text("\(value)").font(ArcanaFont.number(26, weight: .heavy)).foregroundStyle(color)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(Theme.statsBg, in: RoundedRectangle(cornerRadius: 3))
        .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(Theme.border, lineWidth: 1))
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

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                ScreenTitle(title: existing == nil ? "カードを作成" : "カードを編集", backLabel: "キャンセル", onBack: { dismiss() })
                    .padding(.top, 12)

                ArcanaSegmented(options: [(CardType.monster, "モンスター"), (.spell, "魔法")], selection: $input.cardType,
                                accent: input.cardType == .spell ? Theme.arcane : Theme.gold)
                    .disabled(existing != nil)

                HStack(alignment: .top, spacing: 12) {
                    PhotosPicker(selection: $photo, matching: .images) {
                        ZStack {
                            if let imageData, let ui = UIImage(data: imageData) {
                                Image(uiImage: ui).resizable().scaledToFill()
                            } else {
                                VStack(spacing: 4) {
                                    Icon(.plus, size: 20, color: Theme.gold)
                                    Text("画像").font(ArcanaFont.sans(10)).foregroundStyle(Theme.muted)
                                }
                            }
                        }
                        .frame(width: 76, height: 76)
                        .clipShape(RoundedRectangle(cornerRadius: Theme.radiusButton))
                        .overlay(RoundedRectangle(cornerRadius: Theme.radiusButton).strokeBorder(Theme.border, style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
                    }
                    .accessibilityLabel("画像を選ぶ")
                    ArcanaTextField(label: "カード名", text: $input.name, placeholder: input.cardType == .monster ? "蒼焔のドラゴン" : "雷刃の呪文")
                }

                if input.cardType == .monster { monsterFields } else { spellFields }

                HStack {
                    Text(input.cardType == .monster
                         ? (statsOK ? "合計 \(tier) = \(tier)族" : "合計 \((input.attack ?? 0) + (input.defense ?? 0)) / \(tier)族")
                         : rules.describe(target: input.effectTarget, action: input.effectAction, value: input.effectValue))
                        .font(ArcanaFont.sans(12))
                        .foregroundStyle(input.cardType == .monster && !statsOK ? Theme.attack : Theme.heal)
                    Spacer()
                    Text("\(input.cardType == .monster ? "召喚" : "発動")コスト \(cost)")
                        .font(ArcanaFont.sans(12, weight: .semibold)).foregroundStyle(Theme.gold)
                }
                .padding(12)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.radiusButton))
                .overlay(RoundedRectangle(cornerRadius: Theme.radiusButton).strokeBorder(Theme.borderSoft, lineWidth: 1))

                if let error { ErrorBanner(message: error) }

                Button {
                    Task { await save() }
                } label: {
                    if busy { ProgressView().tint(Theme.onGold) } else { Text("保存する") }
                }
                .buttonStyle(.arcanaPrimary)
                .disabled(busy || input.name.trimmingCharacters(in: .whitespaces).isEmpty || (input.cardType == .monster && !statsOK))
            }
            .padding(.horizontal, 20)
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
                }
            }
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
                Text(label).font(ArcanaFont.sans(13, weight: .semibold)).foregroundStyle(Theme.text)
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
