# The window « Attaquer » of the card of the turn of an NPC or an enemy, for the game master
# (game_tables/board_tokens/attack_rolls/_choose, decisions of Anthony, 5 December): the characters of the players each
# attack reaches (TurnAttacks::CreatureReach), greyed beyond, like the window of a player (TurnAttacksHelper), and the
# attack it is at on its turn when it makes several (« Attaques multiples »). Then the window of its roll
# (attack_rolls/_roll_window, decision of Anthony, 5 December): the die first, what it says and « Lancer les dégâts »
# once it stops, the damage rolled in the same window
module CreatureAttacksHelper
  # Where the window of a roll of « Attaquer » shows, in the middle of the room of the game master
  ROLL_WINDOW_ID = "creature-attack-roll".freeze
  # The lines and the button that wait for the die to stop (data-settled, dice_roll_animation_controller.js)
  AFTER_THE_DIE_CLASSES = "invisible opacity-0 transition-opacity duration-300 " \
                          "group-has-[[data-settled]]/attack-roll:visible " \
                          "group-has-[[data-settled]]/attack-roll:opacity-100".freeze
  # What the roll to hit says once the die stops, by its line in the feed
  RESULT_KEYS = {
    "creature_attack_hit" => "game_tables.board_tokens.attack_rolls.roll_window.hit",
    "creature_attack_missed" => "game_tables.board_tokens.attack_rolls.roll_window.missed",
    "creature_attack_rolled" => "game_tables.board_tokens.attack_rolls.roll_window.rolled",
    "creature_damage_rolled" => "game_tables.board_tokens.attack_rolls.roll_window.damage_rolled",
    "creature_damage_dealt" => "game_tables.board_tokens.attack_rolls.roll_window.damage_dealt"
  }.freeze

  # « Touché : Pip, 13 contre une CA de 12. », « 6 perforants. », « 6 dégâts perforants. Pip perd 6 PV. »
  def creature_attack_result_text(chat_message, target)
    params = chat_message.event_params
    t(RESULT_KEYS.fetch(chat_message.event_key), target: target&.token&.numbered_name, total: params["total"],
                                                 armor_class: params["armor_class"], kind: params["damage_kind"],
                                                 damage: params["damage"],
                                                 critical: creature_critical_text(chat_message))
  end

  # A critical hit says its damage dice are rolled twice, its damage that it was one
  def creature_critical_text(chat_message)
    return "" unless chat_message.event_params["critical"]

    key = creature_damage_line?(chat_message) ? "critical_damage" : "critical"
    t("game_tables.board_tokens.attack_rolls.roll_window.#{key}")
  end

  # A line of its damage, rolled alone or taken from its target: nothing to roll after it
  def creature_damage_line?(chat_message)
    chat_message.event_key.in?(DiceRolls::CreatureAttackRecorder::DAMAGE_EVENT_KEYS.values)
  end

  # Its damage to roll next: a hit, or a roll without an armour class to compare, of an attack with dice of damage
  def creature_attack_damage_next?(chat_message, attack)
    return false unless chat_message.event_key.in?(%w[creature_attack_hit creature_attack_rolled])

    CreatureDamage.parse(attack["damage"]).present?
  end

  # The targets as this attack reaches them, nearest first
  def creature_attack_targets(targets, attack)
    targets.map do |target|
      TurnAttacks::Targets::Target.new(token: target.token, distance: target.distance, status: target.status(attack))
    end
  end

  # The attacks that reach no character on the board, greyed « Hors de portée » as for a player (none without a
  # character on the board: it rolls alone)
  def creature_attacks_out_of_reach(reachable_by_attack, untargeted)
    untargeted ? Set.new : reachable_by_attack.select { |_index, reachable| reachable.empty? }.keys.to_set
  end

  # The attack chosen, or the first one that reaches someone when it reaches nobody
  def creature_attack_chosen(chosen, attacks, out_of_reach)
    return chosen unless out_of_reach.include?(chosen)

    attacks.map(&:last).find { |index| out_of_reach.exclude?(index) } || chosen
  end

  # The character chosen already (the gold card of a reaction), when the attack chosen reaches it
  def creature_attack_aimed(reachable, token_id)
    token_id if token_id && reachable.to_a.any? { |target| target.token.id == token_id }
  end

  # What to do now, as for a player: the characters it reaches lit on the board, the one clicked chosen
  def creature_attack_step_words
    %i[pick change nobody untargeted].index_with { |key| t("game_tables.board_tokens.attack_rolls.choose.step.#{key}") }
  end

  def creature_attack_first_step(words, untargeted, reachable)
    return words[:untargeted] if untargeted

    reachable.empty? ? words[:nobody] : words[:pick]
  end

  # « Attaque 2 sur 3 », on its turn only, for a creature that makes several; nil otherwise
  def creature_attack_count_text(token)
    return unless token.creature_attacks_counted? && token.attacks_per_action > 1

    t("game_tables.board_tokens.attack_rolls.choose.attack_count",
      number: [token.attacks_made + 1, token.attacks_per_action].min, count: token.attacks_per_action)
  end
end
