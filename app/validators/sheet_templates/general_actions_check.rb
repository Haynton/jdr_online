module SheetTemplates
  # The general actions a fighter may take on its turn from the window « Actions » (character_fields.general_actions,
  # decision of 4 December: « Foncer », « Esquiver », « Se cacher »...): one line each, a key, a label and a help in the
  # words of the game, the action of the turn it spends (turn_action, one of character_fields.turn_actions) and what it
  # does on its own, if anything (effect, GeneralActionEffects; condition, a condition of the template it gives its
  # fighter: « Esquiver »), with the setting of its effect (GeneralActionEffects::PARAMETER). One that spends a use of a
  # resource of the character (resource: Second Wind, Action Surge) is offered to those that have it, and may spend no
  # action of the turn. And what a player describes in their own words, on their turn (improvised_action) or out
  # of it (improvised_reaction): the action of the turn it spends
  class GeneralActionsCheck < Check
    PARAMETERS = (%w[key label help turn_action effect condition resource] + GeneralActionEffects.parameters).freeze
    MAX_ACTIONS = 16
    HELP_MAX_LENGTH = 160
    IMPROVISED_KEYS = %w[improvised_action improvised_reaction].freeze

    def call
      actions = settings["general_actions"]
      list_errors = actions.nil? ? [] : general_actions_errors(actions)
      list_errors + IMPROVISED_KEYS.flat_map { |key| improvised_errors(key) }
    end

    private

    def settings
      @sheet_template.character_fields.to_h
    end

    def general_actions_errors(actions)
      return [[:invalid_general_actions, { count: MAX_ACTIONS }]] unless valid_list?(actions)

      actions.flat_map { |action| action_errors(action) } + duplicate_errors(actions)
    end

    def valid_list?(actions)
      actions.is_a?(Array) && actions.all?(Hash) && actions.size.between?(1, MAX_ACTIONS)
    end

    def action_errors(action)
      key = action["key"].to_s
      errors = (action.keys - PARAMETERS).map { |parameter| [:unknown_general_action_parameter, { key:, parameter: }] }
      errors << [:invalid_general_action_key, { key: }] unless valid_key?(action["key"])
      errors << [:invalid_general_action_label, { key:, count: LABEL_MAX_LENGTH }] unless valid_label?(action["label"])
      errors << [:invalid_general_action_help, { key:, count: HELP_MAX_LENGTH }] unless valid_help?(action["help"])
      errors + rule_errors(action, key)
    end

    def rule_errors(action, key)
      errors = []
      errors << [:invalid_general_action_turn_action, { key: }] unless valid_cost?(action)
      resource = action["resource"]
      errors << [:invalid_general_action_resource, { key: }] unless resource.nil? || valid_key?(resource)
      errors << [:invalid_general_action_condition, { key: }] unless declared_condition?(action["condition"])
      errors + effect_errors(action, key)
    end

    # No action of the turn only for one paid by a resource
    def valid_cost?(action)
      turn_action?(action["turn_action"]) || (action["turn_action"].nil? && action["resource"])
    end

    def effect_errors(action, key)
      return [] if action["effect"].nil?

      effect = GeneralActionEffects.find(action["effect"])
      return [[:invalid_general_action_effect, { key: }]] unless effect
      return [] unless effect::PARAMETER

      effect.value_errors(action[effect::PARAMETER], settings).map { |error| [error, { key: }] }
    end

    def declared_condition?(key)
      key.nil? || Array(settings["conditions"]).any? { |condition| condition.is_a?(Hash) && condition["key"] == key }
    end

    def valid_help?(help)
      help.nil? || (help.is_a?(String) && help.length <= HELP_MAX_LENGTH)
    end

    def duplicate_errors(actions)
      keys = actions.pluck("key").compact
      keys.select { |key| keys.count(key) > 1 }.uniq.map { |key| [:duplicate_general_action, { key: }] }
    end

    def improvised_errors(key)
      improvised = settings[key]
      return [] if improvised.nil? || valid_improvised?(improvised)

      [[:"invalid_#{key}", {}]]
    end

    def valid_improvised?(improvised)
      improvised.is_a?(Hash) && improvised.keys == ["turn_action"] && turn_action?(improvised["turn_action"])
    end
  end
end
