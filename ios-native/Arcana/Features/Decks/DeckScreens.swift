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
                    .padding(.top, 12)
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
            .padding(.horizontal, 20)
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
                .frame(width: 36, height: 36)
                .background(Theme.gold, in: RoundedRectangle(cornerRadius: Theme.radiusButton))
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
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(deck.name).font(ArcanaFont.serif(16)).foregroundStyle(Theme.text)
                Spacer()
                Badge(deck.validForBattle ? "バトル可" : "条件未達", kind: deck.validForBattle ? .ok : .ng)
            }
            HStack {
                Text("\(deck.totalCount) / \(rules.deck.maxCards)枚")
                    .font(ArcanaFont.number(12, weight: .semibold)).foregroundStyle(deck.validForBattle ? Theme.gold : Theme.attack)
                Spacer()
                Text("モンスター \(deck.monsterCount) · 魔法 \(deck.spellCount)")
                    .font(ArcanaFont.sans(11)).foregroundStyle(Theme.muted)
            }
            HPBar(value: deck.totalCount, max: rules.deck.maxCards, height: 3)
                .opacity(0.9)
        }
        .panel(padding: 14, fill: selected ? Theme.surface2 : Theme.surface)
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

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ScreenTitle(title: deck?.name ?? "", backLabel: "マイデッキ", onBack: { dismiss() }, trailing: AnyView(menu))
                    .padding(.top, 12)
                if let deck {
                    rulesPanel(deck)
                    if let error { ErrorBanner(message: error) }
                    HStack {
                        SectionLabel("デッキ内 \(deck.totalCount)枚")
                        Spacer()
                        Text("タップで外す").font(ArcanaFont.sans(11)).foregroundStyle(Theme.dim)
                    }
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 12) {
                        ForEach(deck.cards ?? []) { card in
                            Button { Task { await remove(card) } } label: { CardView(card: card, width: 106) }
                                .buttonStyle(.plain)
                                .accessibilityHint("デッキから外す")
                        }
                    }
                    Button("カードを追加") { adding = true }
                        .buttonStyle(.arcanaPrimary)
                        .disabled(deck.totalCount >= app.rules.deck.maxCards)
                } else {
                    ProgressView().tint(Theme.gold).frame(maxWidth: .infinity).padding(40)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .arcanaBackground()
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $adding) {
            if let deck {
                AddCardSheet(deck: deck) { updated in self.deck = updated }
                    .presentationDetents([.large, .medium])
                    .presentationBackground(Theme.bg)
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
        return VStack(alignment: .leading, spacing: 6) {
            ruleLine("\(r.maxCards)枚以内（\(deck.totalCount)枚）", ok: deck.totalCount <= r.maxCards)
            ruleLine("モンスター\(r.minMonster)枚以上（\(deck.monsterCount)枚）", ok: deck.monsterCount >= r.minMonster)
            ruleLine("魔法\(r.minSpell)枚以上（\(deck.spellCount)枚）", ok: deck.spellCount >= r.minSpell)
            ruleLine("300族は\(r.maxTier300)枚まで（\(deck.tier300Count)枚）", ok: deck.tier300Count <= r.maxTier300)
        }
        .panel(padding: 14)
    }

    private func ruleLine(_ text: String, ok: Bool) -> some View {
        HStack(spacing: 8) {
            Icon(ok ? .check : .close, size: 14, color: ok ? Theme.heal : Theme.attack, lineWidth: 2)
            Text(text).font(ArcanaFont.sans(12)).foregroundStyle(ok ? Theme.text : Theme.attack)
        }
    }

    private func load() async {
        do { deck = try await app.api.deck(id: deckId) } catch { self.error = app.handle(error) }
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
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("カードを追加").font(ArcanaFont.serif(20)).foregroundStyle(Theme.text)
                Spacer()
                Button("完了") { dismiss() }.font(ArcanaFont.sans(15, weight: .semibold)).foregroundStyle(Theme.gold)
            }
            ArcanaSegmented(options: [(.all, "すべて"), (.monster, "モンスター"), (.spell, "魔法")], selection: $filter)
            if let error { ErrorBanner(message: error) }
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(candidates) { card in
                        row(card)
                        Rectangle().fill(Theme.borderSoft).frame(height: 1)
                    }
                }
                Text("\(deck.totalCount) / \(app.rules.deck.maxCards)枚 · 300族は\(app.rules.deck.maxTier300)枚まで入れられます")
                    .font(ArcanaFont.sans(11)).foregroundStyle(Theme.dim).padding(.top, 12)
            }
        }
        .padding(20)
        .task { cards = (try? await app.api.cards()) ?? [] }
    }

    private func row(_ card: Card) -> some View {
        let inDeck = deck.cardIds.contains(card.id)
        return HStack(spacing: 12) {
            CardArt(card: card, runeSize: 18).frame(width: 36, height: 36)
            VStack(alignment: .leading, spacing: 3) {
                Text(card.name).font(ArcanaFont.serif(14)).foregroundStyle(Theme.text)
                Text(card.isMonster
                     ? "\(card.tier ?? 0)族 · コスト\(card.cost) · ATK \(card.attack ?? 0) / DEF \(card.defense ?? 0)"
                     : "魔法 · コスト\(card.cost) · \(card.effectDescription ?? "")")
                    .font(ArcanaFont.sans(11)).foregroundStyle(Theme.muted).lineLimit(1)
            }
            Spacer()
            if inDeck {
                Text("追加済み").font(ArcanaFont.sans(11)).foregroundStyle(Theme.dim)
            } else {
                Button { Task { await add(card) } } label: {
                    Icon(.plus, size: 14, color: Theme.onGold, lineWidth: 2.4)
                        .frame(width: 30, height: 30)
                        .background(Theme.gold, in: RoundedRectangle(cornerRadius: Theme.radiusButton))
                }
                .accessibilityLabel("\(card.name)を追加")
            }
        }
        .padding(.vertical, 10)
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
