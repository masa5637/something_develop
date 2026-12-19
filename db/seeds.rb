# db/seeds.rb
# CPU対戦用のカードとデッキを作成します。何度実行しても同じ結果になります。
# 既存のCPUカードは名前が同じなら数値を更新し、CPUのデッキは作り直します。

cpu_user = User.find_or_create_by!(email: "cpu_bot@arcana.local") do |u|
  u.password = SecureRandom.hex(16)
  u.username = "CPU"
end

# ---- ヘルパー ----

def monster_def(name, tier, atk, defn)
  { name: name, card_type: "monster", tier: tier, attack: atk, defense: defn }
end

def spell_def(name, target, action, value = nil)
  { name: name, card_type: "spell", effect_target: target, effect_action: action, effect_value: value }
end

def upsert_cards(user, defs)
  defs.each_with_object({}) do |attrs, pool|
    card = user.cards.find_or_initialize_by(name: attrs[:name])
    card.assign_attributes(attrs)
    card.save!
    pool[attrs[:name]] = card
  end
end

def build_deck(user, deck_name, card_names, pool)
  raise "デッキ「#{deck_name}」に重複したカードがあります" if card_names.uniq.size != card_names.size

  cards = card_names.map do |n|
    pool.fetch(n) { raise "カード「#{n}」がカードプールにありません（#{deck_name}）" }
  end

  deck = user.decks.find_or_create_by!(name: deck_name)
  deck.cards = cards
  deck.reload

  mark = deck.valid_for_battle? ? "OK" : "NG"
  puts "#{mark} #{deck_name}: #{deck.total_count}枚（モンスター#{deck.monster_count} / 魔法#{deck.spell_count} / 300族#{deck.tier_300_count}）"
end

# 旧バージョンの1デッキ構成を削除（難易度ごとに複数デッキから選ぶ方式に変更したため）
cpu_user.decks.where(name: %w[CPU_EASY_DECK CPU_MID_DECK CPU_HARD_DECK]).destroy_all

# =====================================================
# 弱（EASY）：100〜150族中心、魔法は弱いダメージ・回復のみ
# =====================================================

easy_pool = upsert_cards(cpu_user, [
  monster_def("錆びた剣士",       100, 40,  60),
  monster_def("弱きゴブリン",     100, 60,  40),
  monster_def("野良スライム",     100, 30,  70),
  monster_def("見習い弓兵",       100, 70,  30),
  monster_def("小石の壁",         150, 50,  100),
  monster_def("灯の精霊",         150, 100, 50),
  monster_def("森のウサギ兵",     150, 80,  70),
  monster_def("苔むしたゴーレム", 150, 40,  110),
  monster_def("迷い狼",           150, 110, 40),
  monster_def("若き騎士",         200, 100, 100),
  monster_def("洞窟のトロル",     200, 130, 70),

  spell_def("弱火の矢",     "enemy_monster", "damage",   30),
  spell_def("簡易治癒",     "self_player",   "heal",     100),
  spell_def("応急手当",     "self_monster",  "heal",     50),
  spell_def("小さな鼓舞",   "self_monster",  "atk_up",   20),
  spell_def("石つぶて",     "enemy_player",  "damage",   100),
  spell_def("弱体の霧",     "enemy_monster", "atk_down", 20)
])

build_deck(cpu_user, "CPU_EASY_草原の守り手", [
  "小石の壁", "苔むしたゴーレム", "野良スライム", "錆びた剣士", "森のウサギ兵", "若き騎士", "弱きゴブリン",
  "簡易治癒", "応急手当", "小さな鼓舞", "弱火の矢", "弱体の霧"
], easy_pool)

build_deck(cpu_user, "CPU_EASY_小鬼の群れ", [
  "弱きゴブリン", "見習い弓兵", "灯の精霊", "迷い狼", "洞窟のトロル", "錆びた剣士", "野良スライム",
  "弱火の矢", "石つぶて", "小さな鼓舞", "弱体の霧", "簡易治癒"
], easy_pool)

build_deck(cpu_user, "CPU_EASY_旅立ちの一団", [
  "若き騎士", "森のウサギ兵", "灯の精霊", "小石の壁", "弱きゴブリン", "野良スライム", "迷い狼",
  "弱火の矢", "応急手当", "簡易治癒", "小さな鼓舞", "石つぶて"
], easy_pool)

# =====================================================
# 中（MID）：150〜200族中心、300族は1体、全体ダメージや破壊が入る
# =====================================================

mid_pool = upsert_cards(cpu_user, [
  monster_def("影走りの斥候",     100, 70,  30),
  monster_def("森の番人",         150, 70,  80),
  monster_def("雷光の射手",       150, 110, 40),
  monster_def("炎の剣士",         150, 100, 50),
  monster_def("湖の騎士",         150, 60,  90),
  monster_def("鉄壁の戦士",       200, 100, 100),
  monster_def("疾風の狼",         200, 140, 60),
  monster_def("岩砕きの巨人",     200, 120, 80),
  monster_def("氷の守護兵",       200, 70,  130),
  monster_def("古樹の精霊",       200, 90,  110),
  monster_def("嵐を呼ぶ魔導士",   200, 150, 50),
  monster_def("灼熱の竜騎兵",     300, 180, 120),
  monster_def("大地の巨獣",       300, 130, 170),

  spell_def("火炎弾",       "enemy_monster",     "damage",   80),
  spell_def("強化の儀式",   "self_monster",      "atk_up",   40),
  spell_def("雷の鎖",       "enemy_all_monster", "damage",   50),
  spell_def("癒しの泉",     "self_player",       "heal",     200),
  spell_def("鉄壁の加護",   "self_monster",      "heal",     100),
  spell_def("衰弱の呪い",   "enemy_monster",     "atk_down", 50),
  spell_def("魔力の奔流",   "enemy_player",      "damage",   150),
  spell_def("裁きの雷",     "enemy_monster",     "destroy")
])

build_deck(cpu_user, "CPU_MID_烈火の軍勢", [
  "炎の剣士", "疾風の狼", "雷光の射手", "影走りの斥候", "岩砕きの巨人", "嵐を呼ぶ魔導士", "灼熱の竜騎兵", "鉄壁の戦士", "森の番人",
  "火炎弾", "強化の儀式", "魔力の奔流", "雷の鎖", "衰弱の呪い", "癒しの泉", "鉄壁の加護"
], mid_pool)

build_deck(cpu_user, "CPU_MID_蒼氷の守り", [
  "氷の守護兵", "湖の騎士", "古樹の精霊", "鉄壁の戦士", "森の番人", "岩砕きの巨人", "大地の巨獣", "炎の剣士", "疾風の狼",
  "鉄壁の加護", "癒しの泉", "衰弱の呪い", "火炎弾", "裁きの雷", "強化の儀式", "雷の鎖"
], mid_pool)

build_deck(cpu_user, "CPU_MID_森と雷の連合", [
  "古樹の精霊", "雷光の射手", "森の番人", "影走りの斥候", "湖の騎士", "嵐を呼ぶ魔導士", "鉄壁の戦士", "疾風の狼", "灼熱の竜騎兵",
  "火炎弾", "雷の鎖", "強化の儀式", "癒しの泉", "魔力の奔流", "鉄壁の加護", "裁きの雷"
], mid_pool)

# =====================================================
# 強（HARD）：200〜300族中心、300族2体、破壊・全体破壊・大ダメージ
# =====================================================

hard_pool = upsert_cards(cpu_user, [
  monster_def("闇討ちの暗殺者",   150, 130, 20),
  monster_def("雷帝の使い魔",     150, 100, 50),
  monster_def("聖域の番人",       150, 50,  100),
  monster_def("魔剣の舞姫",       150, 120, 30),
  monster_def("深淵の魔導士",     200, 160, 40),
  monster_def("鋼鉄の守護者",     200, 60,  140),
  monster_def("暗黒騎士ゼルク",   200, 130, 70),
  monster_def("氷獄の女王",       200, 110, 90),
  monster_def("灼炎の巨人",       200, 150, 50),
  monster_def("狂乱の戦鬼",       200, 140, 60),
  monster_def("断罪の執行者",     200, 120, 80),
  monster_def("不滅の盾騎士",     200, 50,  150),
  monster_def("黒鉄の重装兵",     200, 90,  110),
  monster_def("古龍ヴァルガ",     300, 200, 100),
  monster_def("冥府の騎士",       300, 150, 150),
  monster_def("終焉の剣聖",       300, 230, 70),
  monster_def("虚無の竜",         300, 120, 180),

  spell_def("破滅の一撃",   "enemy_monster",     "destroy"),
  spell_def("終焉の宣告",   "enemy_all_monster", "destroy"),
  spell_def("灼熱の連鎖",   "enemy_all_monster", "damage",   120),
  spell_def("絶望の呪縛",   "enemy_monster",     "atk_down", 100),
  spell_def("暗黒の波動",   "enemy_player",      "damage",   250),
  spell_def("魂の収穫",     "enemy_player",      "damage",   300),
  spell_def("覇王の号令",   "self_monster",      "atk_up",   80),
  spell_def("神聖の癒し",   "self_player",       "heal",     300),
  spell_def("再生の光",     "self_monster",      "heal",     200)
])

build_deck(cpu_user, "CPU_HARD_終焉の破壊者", [
  "古龍ヴァルガ", "虚無の竜",
  "深淵の魔導士", "灼炎の巨人", "暗黒騎士ゼルク", "氷獄の女王", "闇討ちの暗殺者",
  "雷帝の使い魔", "聖域の番人", "断罪の執行者", "鋼鉄の守護者", "狂乱の戦鬼",
  "破滅の一撃", "終焉の宣告", "灼熱の連鎖", "絶望の呪縛", "暗黒の波動", "魂の収穫", "再生の光", "覇王の号令"
], hard_pool)

build_deck(cpu_user, "CPU_HARD_鉄壁の覇王", [
  "冥府の騎士", "虚無の竜",
  "鋼鉄の守護者", "不滅の盾騎士", "黒鉄の重装兵", "聖域の番人", "氷獄の女王",
  "暗黒騎士ゼルク", "断罪の執行者", "灼炎の巨人", "雷帝の使い魔", "深淵の魔導士",
  "神聖の癒し", "再生の光", "覇王の号令", "破滅の一撃", "絶望の呪縛", "灼熱の連鎖", "暗黒の波動", "終焉の宣告"
], hard_pool)

build_deck(cpu_user, "CPU_HARD_紅蓮の殲滅者", [
  "終焉の剣聖", "古龍ヴァルガ",
  "狂乱の戦鬼", "闇討ちの暗殺者", "魔剣の舞姫", "灼炎の巨人", "深淵の魔導士",
  "暗黒騎士ゼルク", "雷帝の使い魔", "断罪の執行者", "氷獄の女王", "黒鉄の重装兵",
  "魂の収穫", "暗黒の波動", "覇王の号令", "灼熱の連鎖", "破滅の一撃", "絶望の呪縛", "神聖の癒し", "終焉の宣告"
], hard_pool)

puts "CPUデッキの作成が完了しました"