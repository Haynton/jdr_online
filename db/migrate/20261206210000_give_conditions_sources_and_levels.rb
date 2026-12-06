# The rest of Anthony's bug 11 of 6 December: what a character keeps of its conditions besides their keys (the
# creature that frightens or grapples it, its level of exhaustion), and the rules the templates and the copies of the
# tables made before get for them: frightened and grappled name their source, invisible is unseen, paralyzed and
# unconscious are hit critically up close, each level of exhaustion takes 2 from the d20 and a cell from the speed,
# and every character strikes unarmed (its name in the language of the template, read on the label of blinded). Only
# the conditions of a template that declares their attack modes (GiveConditionsTheirAttackModes); a rule already there
# is left as it is
class GiveConditionsSourcesAndLevels < ActiveRecord::Migration[8.1]
  # Plain records, so that the migration does not depend on the models of today
  class TemplateRecord < ApplicationRecord
    self.table_name = "sheet_templates"
  end

  class TableRecord < ApplicationRecord
    self.table_name = "game_tables"
  end

  SOURCE_MODES = { "frightened" => "source_in_sight", "grappled" => "target_is_not_source" }.freeze
  CRITICAL_UP_CLOSE = %w[paralyzed unconscious].freeze
  UNARMED_STRIKE_NAMES = { "Aveuglé" => "Frappe à mains nues", "Blinded" => "Unarmed Strike" }.freeze
  BONUS_STRIKE_ACTION = "bonus_action".freeze

  def up
    add_column :characters, :condition_details, :jsonb, default: {}, null: false
    change_everywhere(adding: true)
  end

  def down
    change_everywhere(adding: false)
    remove_column :characters, :condition_details
  end

  private

  def change_everywhere(adding:)
    TemplateRecord.reset_column_information
    TemplateRecord.find_each do |template|
      template.update_columns(character_fields: character_fields_for(template.character_fields, adding:))
    end
    TableRecord.where.not(template_snapshot: nil).find_each do |game_table|
      snapshot = game_table.template_snapshot.to_h
      snapshot["character_fields"] &&= character_fields_for(snapshot["character_fields"], adding:)
      game_table.update_columns(template_snapshot: snapshot)
    end
  end

  def character_fields_for(character_fields, adding:)
    conditions = character_fields.is_a?(Hash) && character_fields["conditions"]
    return character_fields unless conditions.is_a?(Array) && conditions.all?(Hash)
    return character_fields unless conditions.any? { |condition| condition.key?("attack_modes") }

    cell_length = character_fields.dig("grid", "cell_length")
    changed = conditions.map { |condition| condition_for(condition, cell_length, adding:) }
    with_strikes(character_fields.merge("conditions" => changed), conditions, adding:)
  end

  def condition_for(condition, cell_length, adding:)
    return without_rules(condition) unless adding

    case condition["key"]
    when *SOURCE_MODES.keys then with_source(condition)
    when *CRITICAL_UP_CLOSE then with_attack_modes(condition, "critical_up_close" => true)
    when "invisible" then condition.reverse_merge("unseen" => true)
    when "exhaustion" then with_levels(condition, cell_length)
    else condition
    end
  end

  def with_source(condition)
    modes = { "attacking" => "disadvantage", "attacking_when" => SOURCE_MODES[condition["key"]] }
    with_attack_modes(condition.reverse_merge("has_source" => true), modes)
  end

  def with_attack_modes(condition, modes)
    condition.merge("attack_modes" => modes.merge(condition["attack_modes"].to_h))
  end

  def with_levels(condition, cell_length)
    return condition if condition.key?("per_level") || !condition["levels"]

    condition.merge("per_level" => { "d20_penalty" => 2, "speed_penalty" => cell_length }.compact)
  end

  def without_rules(condition)
    modes = condition["attack_modes"]
    condition = condition.except("has_source", "unseen", "per_level")
    return condition unless modes.is_a?(Hash)

    left = modes.except("critical_up_close", "attacking_when")
    left = left.except("attacking") if SOURCE_MODES.key?(condition["key"])
    left.empty? ? condition.except("attack_modes") : condition.merge("attack_modes" => left)
  end

  # The unarmed strike of every character, and the one the Martial Arts give as a bonus action
  def with_strikes(character_fields, conditions, adding:)
    settings = character_fields["weapon_attacks"]
    return character_fields unless settings.is_a?(Hash)

    character_fields = with_martial_arts(character_fields, adding:)
    return character_fields.merge("weapon_attacks" => settings.except("unarmed_strike")) unless adding

    with_unarmed_strike(character_fields, settings, conditions)
  end

  def with_martial_arts(character_fields, adding:)
    fields = character_fields["fields"]
    return character_fields unless fields.is_a?(Array) && fields.all?(Hash)

    character_fields.merge("fields" => fields.map { |field| field_for(field, adding:) })
  end

  def with_unarmed_strike(character_fields, settings, conditions)
    name = UNARMED_STRIKE_NAMES[conditions.find { |condition| condition["key"] == "blinded" }&.dig("label")]
    return character_fields if name.nil? || settings.key?("unarmed_strike")

    strike = { "name" => name, "damage" => 1, "damage_type" => "bludgeoning" }
    character_fields.merge("weapon_attacks" => settings.merge("unarmed_strike" => strike))
  end

  def field_for(field, adding:)
    effects = field["effects"]
    return field unless effects.is_a?(Hash)

    field.merge("effects" => effects.transform_values { |option_effects| effects_for(option_effects, adding:) })
  end

  def effects_for(effects, adding:)
    martial_arts = effects.is_a?(Hash) && effects["martial_arts"]
    return effects unless martial_arts.is_a?(Hash)

    return effects.merge("martial_arts" => martial_arts.except("bonus_strike_action")) unless adding

    effects.merge("martial_arts" => martial_arts.reverse_merge("bonus_strike_action" => BONUS_STRIKE_ACTION))
  end
end
