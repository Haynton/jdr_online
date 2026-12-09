# The registry of what a general action of a turn does on its own besides spending its action of the turn
# (character_fields.general_actions, effect; decision of Anthony, 4 December): « Foncer » adds the speed of the fighter
# to its moves of the turn. One class per effect in app/models/general_action_effects: what it does (apply) and how
# the game master undoes it from the feed on the same turn (undo, FeedUndos::GeneralAction); an action without one only
# writes its line in the feed, the game master applies the rule. An effect reads its own setting of the action
# (PARAMETER, checked by value_errors): the dice of a healing, the action gained. A new effect: its class, its line
# in ALL
module GeneralActionEffects
  ALL = [GeneralActionEffects::Dash, GeneralActionEffects::Heal, GeneralActionEffects::ExtraAction].freeze

  def self.keys
    ALL.map { |effect| effect::KEY }
  end

  def self.parameters
    ALL.filter_map { |effect| effect::PARAMETER }
  end

  def self.find(key)
    ALL.find { |effect| key == effect::KEY }
  end
end
