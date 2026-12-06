module TurnAttacks
  # The modes the conditions of the attacker and of its target give the d20 of an attack (Anthony's bug 11 of
  # 6 December, SRD 5.2.1: blinded, poisoned, prone, restrained, invisible...), declared by the template on each
  # condition (attack_modes, SheetTemplates::ConditionsCheck): attacking, the mode of its own attacks (only those made
  # with attacking_ability when it names one); attacked, the mode of the attacks against it; attacked_from_afar, the
  # one of an attack from further than the next cell when it differs (prone). A condition that has a source
  # (FighterConditions#condition_source_id) says when its attacking mode counts (attacking_when): source_in_sight
  # (frightened: while its source is on the same map, neither hidden nor unseen; any time without a known source),
  # target_is_not_source (grappled: against another target than the one that grapples it)
  class ConditionModes
    Mode = Data.define(:key, :condition)

    def initialize(game_table)
      @declared = game_table.conditions.index_by { |condition| condition["key"] }
      @cell_length = game_table.grid["cell_length"].to_d
    end

    # attacker, target: board tokens (target nil for a roll without target); distance: between them, in the unit of
    # the grid; ability: the key of the ability of the attack, nil when unknown (a creature)
    def for(attacker, target, distance: nil, ability: nil)
      attacking = conditions_of(attacker).filter_map do |condition|
        attacking_mode(condition, attacker, target, ability)
      end
      attacked = conditions_of(target).filter_map { |condition| attacked_mode(condition, up_close?(distance)) }
      attacking + attacked
    end

    # A hit up close on a target whose condition makes it critical (paralyzed, unconscious: critical_up_close)
    def critical_up_close?(target, distance)
      up_close?(distance) &&
        conditions_of(target).any? { |condition| condition.dig("attack_modes", "critical_up_close") }
    end

    private

    def up_close?(distance)
      distance.nil? || distance <= @cell_length
    end

    def conditions_of(token)
      return [] unless token

      token.conditions_holder.conditions.filter_map { |key| @declared[key] if @declared.dig(key, "attack_modes") }
    end

    def attacking_mode(condition, attacker, target, ability)
      modes = condition["attack_modes"]
      return if modes["attacking_ability"] && modes["attacking_ability"] != ability
      return unless counts_against?(modes["attacking_when"], attacker, target, condition["key"])

      mode(modes["attacking"], condition)
    end

    def counts_against?(attacking_when, attacker, target, key)
      source_id = attacker.conditions_holder.condition_source_id(key)
      case attacking_when
      when "source_in_sight" then source_id.nil? || source_in_sight?(source_id, attacker)
      when "target_is_not_source" then source_id.present? && target&.character_id != source_id
      else true
      end
    end

    # On the map of the attacker, shown to the players, without a condition that hides it (invisible: unseen)
    def source_in_sight?(source_id, attacker)
      tokens = attacker.game_map.board_tokens.includes(:character).where(character_id: source_id, hidden: false)
      tokens.any? { |token| token.conditions_holder.conditions.none? { |key| @declared.dig(key, "unseen") } }
    end

    def attacked_mode(condition, up_close)
      modes = condition["attack_modes"]
      mode(up_close ? modes["attacked"] : modes.fetch("attacked_from_afar", modes["attacked"]), condition)
    end

    def mode(key, condition)
      Mode.new(key:, condition: condition["label"]) if key
    end
  end
end
