module TurnAttacks
  # A weapon attack of a player, on their turn or of opportunity: rolled by the server, its damage taken at once.
  # Under the lock of the turn by turn, then of the tokens: two clicks never attack twice with one action
  class WeaponAttack
    class Refused < StandardError; end

    Result = Data.define(:chat_message, :target)
    # The line of the feed of each outcome, written once
    EVENT_KEYS = { hit: "weapon_attack_hit", critical: "weapon_attack_critical", missed: "weapon_attack_missed" }.freeze

    def initialize(attacker, line_index, target_id, opportunity: false, random: Random.new)
      @attacker = attacker
      @opportunity = opportunity
      @line_index = line_index
      @target_id = target_id
      @random = random
      @game_table = attacker.character.game_table
      @settings = @game_table.weapon_attack_rules
      @condition_modes = ConditionModes.new(@game_table)
      @choices = RollChoices.none
    end

    def with_choices(choices) = tap { @choices = choices }

    # A condition the player takes with this attack (TakenConditions: Reckless Attack), on its own turn only
    def taking_condition(key) = tap { @taken_condition = key.presence }

    def call
      ActiveRecord::Base.transaction do
        lock_the_turn
        target = reachable_target
        spend_the_action
        take_the_condition
        Result.new(chat_message: attack(target), target: target.token)
      end
    end

    private

    def lock_the_turn
      turn_by_turn = TurnByTurn.lock.find_by(game_table_id: @game_table.id)
      @attacker.lock!
      raise Refused unless turn_by_turn&.running?
      # On its own turn for an attack, out of it for an attack of opportunity
      raise Refused unless (turn_by_turn.current_board_token_id == @attacker.id) != @opportunity

      @round = turn_by_turn.round
    end

    def line
      @line ||= CharacterSheets::WeaponAttacks.new(@attacker.character).call[@line_index.to_i] or raise Refused
      return @line unless @opportunity
      # A strike of a bonus action (Martial Arts) is never an attack of opportunity
      raise Refused if @line["ranged"] || @line["turn_action"]

      TurnAttacks.in_melee_only(@line)
    end

    def reachable_target
      target = Targets.new(@attacker).find(line, @target_id)
      raise Refused unless target&.reachable?

      # Its hit points live on its character, locked by every other change of them (DamageTaken, the game master)
      [target.token, target.token.character].each(&:lock!)
      target
    end

    def spend_the_action
      key = turn_action
      raise Refused if @opportunity && key.nil?
      return unless key

      raise Refused unless @attacker.spend_for_an_attack(key)
    end

    def take_the_condition
      return unless @taken_condition
      raise Refused if @opportunity

      TakenConditions.new(@attacker.character).take(@taken_condition)
    end

    def attack(target)
      to_hit = roll_to_hit(target)
      outcome = outcome_of(to_hit, target)
      damage = TurnAttacks.roll_weapon_damage(line, outcome, random: @random)
      # Halved by a resistance of the target to the type of the weapon, none for an immunity
      defended = DamageDefenses.new(target.token.character.sheet_fields, target.token.sheet_in_play)
                               .apply(damage&.total.to_i, line["damage_type"])
      taken = take_hit_points(target.token, defended.total)
      record(target, to_hit, outcome, TurnAttacks.damage_params(damage, defended).merge(taken))
    end

    # With the modes the conditions of the attacker and of the target give (ConditionModes), less what the levels of
    # the conditions of the attacker take from its d20 (exhaustion)
    def roll_to_hit(target)
      modes = @condition_modes.for(@attacker, target.token, distance: target.distance, ability: line["ability"])
      conditions = ToHitRoll::Conditions.new(modes:, penalty: ToHitPenalty.of(@attacker.character))
      ToHitRoll.new(@game_table, line["to_hit"].to_i, @choices, random: @random, conditions:).call(target.status)
    end

    # A hit up close on a paralyzed or unconscious target is critical (ConditionModes#critical_up_close?)
    def outcome_of(to_hit, target)
      token = target.token
      @armor_class = token.sheet_in_play[token.character.defense_field&.dig("key")]&.to_i
      natural = to_hit.natural
      return :critical if natural == @settings["critical_hit"]
      return :missed if natural == @settings["critical_miss"]
      return :missed unless @armor_class.nil? || to_hit.total >= @armor_class

      @condition_modes.critical_up_close?(token, target.distance) ? :critical : :hit
    end

    # What it really took of its hit points and of its temporary hit points (taken first), kept on the line of the
    # feed to give it back
    def take_hit_points(token, damage)
      before = [token.hit_points["current"].to_i, token.temporary_hit_points]
      token.change_hit_points(-damage)
      token.save_hit_points
      { hit_points_taken: before.first - token.hit_points["current"].to_i,
        temporary_hit_points_taken: before.last - token.temporary_hit_points }
    end

    def record(target, to_hit, outcome, damage_params)
      ChatMessage.record_event(
        @game_table, EVENT_KEYS.fetch(outcome),
        attacker: @attacker.displayed_name, weapon: line["name"], target: target.token.numbered_name,
        to_hit: to_hit.total, damage_kind: CreatureDamage.parse(line["damage"])&.kind || line["damage_kind"].to_s,
        **damage_params,
        target_token_id: target.token.id, attacker_token_id: @attacker.id,
        turn_action:, round: @round, long_range: target.status == :long, **to_hit.params, armor_class: @armor_class
      )
    end

    # The one of its line first (the unarmed strike of the Martial Arts: « Action bonus »)
    def turn_action
      return @settings["opportunity_turn_action"] if @opportunity

      line["turn_action"] || @settings["turn_action"]
    end
  end
end
