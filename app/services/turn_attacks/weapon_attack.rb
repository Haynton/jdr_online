module TurnAttacks
  # A weapon attack of a player on their turn, from the drawer « Attaquer » (decisions of Anthony, 4 December): a line
  # of their weapons (CharacterSheets::WeaponAttacks, by its place) against a creature within reach (Targets). The
  # server rolls the d20 and the bonus to hit, with the mode the template gives a long range (long_range_mode:
  # disadvantage); it hits when the total reaches the armour class of the target, always on critical_hit (its damage
  # dice rolled twice), never on critical_miss. A hit rolls the damage and takes it from the hit points of the target
  # at once (the game master undoes it from the feed), once the defenses of the target applied to the type of the
  # weapon (DamageDefenses, decision of Anthony, 5 December). The attack spends the action of the turn the template
  # names
  # (turn_action). Under the lock of the turn by turn, then of the attacker and of the target (the order of
  # TokenMovement): two clicks at once never attack twice with one action. Raises Refused when it may not attack.
  # An attack of opportunity (opportunity: true, from the window « Réaction » of the card of the player, decision of
  # Anthony, 5 December): out of its turn only, with a melee weapon, against a creature within its reach, spending
  # the action the template names for it (opportunity_turn_action: « Réaction »). Its d20: ToHitRoll, with what the
  # player chose (RollChoices); its dice, the armour class and the dice of the damage kept on the line, for the window
  # of dice (weapon_attacks/_roll_window)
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

      raise Refused if @attacker.turn_action_spent?(key)

      @attacker.update!(turn_actions_spent: @attacker.turn_actions_spent + [key])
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
        turn_action:, long_range: target.status == :long, **to_hit.params, **{ armor_class: @armor_class }.compact
      )
    end

    # The one of its line first (the unarmed strike of the Martial Arts: « Action bonus »)
    def turn_action
      return @settings["opportunity_turn_action"] if @opportunity

      line["turn_action"] || @settings["turn_action"]
    end
  end
end
