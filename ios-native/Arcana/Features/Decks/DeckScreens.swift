import SwiftUI

/// Tela 15: マイデッキ.
struct DeckListView: View {
    @Environment(AppState.self) private var app
    @State private var decks: [Deck] = []
    @State private var error: String?
    @State private var newDeckName = ""
    @State private var askName = false
    @State private var path: [Deck] = []

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                ScreenTitle(title: "マイデッキ", subtitle: "\(decks.count)個のデッキ", trailing: AnyView(addButton))
                if let error { ErrorBanner(message: error) }
                ForEach(decks) { deck in
                    NavigationLink(value: deck) { DeckRow(deck: deck, rules: app.rules) }
                        .buttonStyle(.plain)
                }
                if decks.isEmpty {
                    Text("デッキがまだありません。右上の＋から作りましょう。")
                        .font(ArcanaFont.sans(13)).foregroundStyle(Theme.muted)
                        .panel()
                }
                VStack(alignment: .leading, spacing: 6) {
                    SectionLabel("デッキのルール")
                    Text("\(app.rules.deck.maxCards)枚以内・モンスター\(app.rules.deck.minMonster)枚以上・魔法\(app.rules.deck.minSpell)枚以上・300族は\(app.rules.deck.maxTier300)枚まで。同じカードは1枚まで。")
                        .font(ArcanaFont.sans(12)).foregroundStyle(Theme.muted)
                }
                .padding(.top, 8)
            }
            .padding(.horizontal, 24)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .refreshable { await load() }
        .arcanaBackground()
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(for: Deck.self) { DeckEditorView(deckId: $0.id) }
        .alert("新しいデッキ", isPresented: $askName) {
            TextField("デッキ名", text: $newDeckName)
            Button("作成") { Task { await create() } }
            Button("キャンセル", role: .cancel) {}
        }
        .task(id: app.dataVersion) { await load() }
    }

    private var addButton: some View {
        Button { newDeckName = ""; askName = true } label: {
            Icon(.plus, size: 18, color: Theme.onGold, lineWidth: 2.2)
                .frame(width: 40, height: 40)
                .background(Theme.gold, in: Circle())
        }
        .accessibilityLabel("デッキを作成")
    }

    private func load() async {
        do { decks = try await app.api.decks(); error = nil } catch { self.error = app.handle(error) }
    }

    private func create() async {
        do {
            _ = try await app.api.createDeck(name: newDeckName)
            app.dataChanged()
        } catch {
            self.error = app.handle(error)
        }
    }
}

struct DeckRow: View {
    let deck: Deck
    let rules: Rules
    var selected = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Text(deck.name).font(ArcanaFont.sans(18, weight: .semibold)).foregroundStyle(Theme.text)
                Spacer()
                Badge(deck.validForBattle ? "バトル可" : "条件未達", kind: deck.validForBattle ? .ok : .ng)
            }
            HStack {
                Text("\(deck.totalCount) / \(rules.deck.maxCards)枚")
                    .font(ArcanaFont.sans(13, weight: .semibold)).foregroundStyle(Theme.gold)
                Spacer()
                Text("モンスター \(deck.monsterCount)・魔法 \(deck.spellCount)")
                    .font(ArcanaFont.sans(13)).foregroundStyle(Theme.muted)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 4).fill(Theme.surface2)
                    RoundedRectangle(cornerRadius: 3).fill(deck.validForBattle ? Theme.gold : Theme.attack)
                        .frame(width: geo.size.width * min(1, Double(deck.totalCount) / Double(max(rules.deck.maxCards, 1))))
                }
            }
            .frame(height: 6)
        }
        .panel(padding: 16, fill: selected ? Theme.surface2 : Theme.surface)
        .overlay {
            if selected { RoundedRectangle(cornerRadius: Theme.radiusPanel).strokeBorder(Theme.gold, lineWidth: 1.5) }
        }
    }
}

/// Tela 16: デッキ編集.
struct DeckEditorView: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    let deckId: Int
    @State private var deck: Deck?
    @State private var error: String?
    @State private var adding = false
    @State private var renaming = false
    @State private var newName = ""
    @State private var confirmDelete = false
    @State private var tab = 0
    @State private var allCards: [Card] = []
    @State private var cardWidth: CGFloat = 110

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ScreenTitle(title: deck?.name ?? "", backLabel: "マイデッキ", onBack: { dismiss() }, trailing: AnyView(menu))
                if let deck {
                    rulesPanel(deck)
                    if let error { ErrorBanner(message: error) }
                    let inDeck = Set(deck.cardIds)
                    let owned = allCards.filter { !inDeck.contains($0.id) }
                    ArcanaSegmented(options: [(0, "デッキ内 \(deck.totalCount)"), (1, "所持カード \(owned.count)")], selection: $tab)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3), spacing: 10) {
                        if tab == 0 {
                            ForEach(deck.cards ?? []) { card in
                                Button { Task { await remove(card) } } label: { CardView(card: card, width: cardWidth) }
                                    .buttonStyle(.plain)
                                    .accessibilityHint("デッキから外す")
                            }
                        } else {
                            ForEach(owned) { card in
                                Button { Task { await add(card) } } label: { CardView(card: card, width: cardWidth) }
                                    .buttonStyle(.plain)
                                    .accessibilityHint("デッキに入れる")
                            }
                        }
                    }
                    Text(tab == 0 ? "タップでデッキから外す" : "タップでデッキに入れる")
                        .font(ArcanaFont.sans(12)).foregroundStyle(Theme.dim)
                    Button("カードを追加") { adding = true }
                        .buttonStyle(.arcanaPrimary)
                        .disabled(deck.totalCount >= app.rules.deck.maxCards)
                } else {
                    ProgressView().tint(Theme.gold).frame(maxWidth: .infinity).padding(40)
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { cardWidth = floor(($0 - 48 - 12) / 3) }
        .arcanaBackground()
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $adding) {
            if let deck {
                AddCardSheet(deck: deck) { updated in self.deck = updated }
                    .presentationDetents([.fraction(0.72), .large])
                    .presentationDragIndicator(.visible)
                    .presentationCornerRadius(28)
                    .presentationBackground(Theme.surface)
            }
        }
        .alert("デッキ名を変更", isPresented: $renaming) {
            TextField("デッキ名", text: $newName)
            Button("保存") { Task { await rename() } }
            Button("キャンセル", role: .cancel) {}
        }
        .confirmationDialog("このデッキを削除しますか？", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("削除する", role: .destructive) { Task { await delete() } }
        }
        .task { await load() }
    }

    private var menu: some View {
        Menu {
            Button("名前を変更") { newName = deck?.name ?? ""; renaming = true }
            Button("デッキを削除", role: .destructive) { confirmDelete = true }
        } label: {
            Text("編集").font(ArcanaFont.sans(14, weight: .semibold)).foregroundStyle(Theme.gold)
                .frame(height: 36).padding(.horizontal, 6)
        }
    }

    private func rulesPanel(_ deck: Deck) -> some View {
        let r = app.rules.deck
        return VStack(alignment: .leading, spacing: 8) {
            ruleLine("\(r.maxCards)枚以内（\(deck.totalCount)枚）", ok: deck.totalCount <= r.maxCards)
            ruleLine("モンスター\(r.minMonster)枚以上（\(deck.monsterCount)枚）", ok: deck.monsterCount >= r.minMonster)
            ruleLine("魔法\(r.minSpell)枚以上（\(deck.spellCount)枚）", ok: deck.spellCount >= r.minSpell)
            ruleLine("300族は\(r.maxTier300)枚まで（\(deck.tier300Count)枚）", ok: deck.tier300Count <= r.maxTier300)
        }
        .panel(padding: 14)
    }

    private func ruleLine(_ text: String, ok: Bool) -> some View {
        HStack(spacing: 8) {
            Text(ok ? "✓" : "✕").font(ArcanaFont.sans(14, weight: .semibold)).foregroundStyle(ok ? Theme.heal : Theme.attack)
            Text(text).font(ArcanaFont.sans(13)).foregroundStyle(ok ? Theme.text : Theme.attack)
        }
    }

    private func load() async {
        do {
            deck = try await app.api.deck(id: deckId)
            allCards = try await app.api.cards()
        } catch { self.error = app.handle(error) }
    }

    private func add(_ card: Card) async {
        do {
            deck = try await app.api.addCard(deckId: deckId, cardId: card.id)
            app.dataChanged()
            error = nil
        } catch {
            self.error = app.handle(error)
        }
    }

    private func remove(_ card: Card) async {
        do {
            deck = try await app.api.removeCard(deckId: deckId, cardId: card.id)
            app.dataChanged()
        } catch {
            self.error = app.handle(error)
        }
    }

    private func rename() async {
        do {
            deck = try await app.api.renameDeck(id: deckId, name: newName)
            app.dataChanged()
        } catch {
            self.error = app.handle(error)
        }
    }

    private func delete() async {
        do {
            try await app.api.deleteDeck(id: deckId)
            app.dataChanged()
            dismiss()
        } catch {
            self.error = app.handle(error)
        }
    }
}

/// Tela 17: カードを追加（シート）.
struct AddCardSheet: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State var deck: Deck
    var onChange: (Deck) -> Void
    @State private var cards: [Card] = []
    @State private var filter: CardFilter = .all
    @State private var error: String?

    private var candidates: [Card] {
        cards.filter { card in
            switch filter {
            case .all: true
            case .monster: card.isMonster
            case .spell: card.isSpell
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Text("カードを追加").font(ArcanaFont.serif(20)).tracking(1).foregroundStyle(Theme.text)
                Spacer()
                Button("完了") { dismiss() }.font(ArcanaFont.sans(16, weight: .semibold)).foregroundStyle(Theme.gold)
            }
            ArcanaSegmented(options: [(.all, "すべて"), (.monster, "モンスター"), (.spell, "魔法")], selection: $filter)
            if let error { ErrorBanner(message: error) }
            ScrollView {
                VStack(spacing: 16) {
                    ForEach(candidates) { card in row(card) }
                }
                Text("300族は\(app.rules.deck.maxTier300)枚まで入れられます")
                    .font(ArcanaFont.sans(12)).foregroundStyle(Theme.dim).padding(.top, 16)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 24)
        .task { cards = (try? await app.api.cards()) ?? [] }
    }

    private func row(_ card: Card) -> some View {
        let inDeck = deck.cardIds.contains(card.id)
        return HStack(spacing: 12) {
            CardArt(card: card, runeSize: 20)
                .frame(width: 44, height: 56)
                .clipShape(RoundedRectangle(cornerRadius: 8))
            VStack(alignment: .leading, spacing: 3) {
                Text(card.name).font(ArcanaFont.sans(15, weight: .semibold)).foregroundStyle(Theme.text)
                Text(card.isMonster
                     ? "\(card.tier ?? 0)族・コスト\(card.cost)・ATK \(card.attack ?? 0) DEF \(card.defense ?? 0)"
                     : "魔法・コスト\(card.cost)・\(card.effectDescription ?? "")")
                    .font(ArcanaFont.sans(12)).foregroundStyle(Theme.muted).lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if inDeck {
                Text("追加済み").font(ArcanaFont.sans(11, weight: .semibold)).foregroundStyle(Theme.dim)
                    .frame(width: 56, height: 36).background(Theme.surface2, in: RoundedRectangle(cornerRadius: 5))
            } else {
                Button { Task { await add(card) } } label: {
                    Text("＋").font(ArcanaFont.sans(15, weight: .semibold)).foregroundStyle(Theme.onGold)
                        .frame(width: 44, height: 36)
                        .background(Theme.gold, in: RoundedRectangle(cornerRadius: 5))
                }
                .accessibilityLabel("\(card.name)を追加")
            }
        }
    }

    private func add(_ card: Card) async {
        do {
            deck = try await app.api.addCard(deckId: deck.id, cardId: card.id)
            onChange(deck)
            app.dataChanged()
            error = nil
        } catch {
            self.error = app.handle(error)
        }
    }
}
