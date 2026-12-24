module Api
  module V1
    # モデルの定数をそのまま返す（iOS 側に数値を直書きしないため）
    class RulesController < BaseController
      skip_before_action :authenticate!

      def show
        render json: {
          card: {
            tiers: Card::TIERS,
            max_cost: Card::MAX_COST,
            max_effect_value: Card::MAX_EFFECT_VALUE,
            monster_costs: Card::MONSTER_COSTS,
            effect_targets: Card::EFFECT_TARGETS,
            target_costs: Card::TARGET_COSTS,
            effect_actions: Card::EFFECT_ACTIONS,
            action_costs: Card::ACTION_COSTS,
            value_cost_actions: Card::VALUE_COST_ACTIONS,
            value_cost_step: Card::VALUE_COST_STEP,
            actions_require_value: Card::ACTIONS_REQUIRE_VALUE,
            action_targets: Card::ACTION_TARGETS,
            value_cost_extra: Card::VALUE_COST_EXTRA,
            count_actions: Card::COUNT_ACTIONS.keys,
            max_count: Card::MAX_COUNT,
            single_target_effects: Game::SINGLE_TARGET_EFFECTS
          },
          deck: {
            max_cards: Deck::MAX_CARDS,
            min_monster: Deck::MIN_MONSTER,
            min_spell: Deck::MIN_SPELL,
            max_tier_300: Deck::MAX_TIER_300
          },
          game: {
            player_start_hp: Game::PLAYER_START_HP,
            cpu_start_hp: Game::CPU_START_HP,
            hand_size: Game::HAND_SIZE,
            field_limit: Game::FIELD_LIMIT,
            start_cost: Game::START_COST,
            cost_refund_rate: Game::COST_REFUND_RATE,
            start_mana: Game::START_MANA,
            max_mana: Game::MAX_MANA,
            mana_per_kill: Game::MANA_PER_KILL
          },
          difficulties: Game::DIFFICULTIES.map { |key, label| { key: key, label: label } }
        }
      end
    end
  end
end
