# The conditions that change the d20 of an attack (Anthony's bug 11 of 6 December): the templates and the copies of the
# tables made before get the attack modes of their conditions (blinded, invisible, prone...) and the condition
# reckless that Reckless Attack takes, in the language of the template (read on the label of blinded). Only a list of
# conditions whose dice have the modes advantage and disadvantage; a condition that declares them already, or a
# reckless one already there, is left as it is
class GiveConditionsTheirAttackModes < ActiveRecord::Migration[8.1]
  # Plain records, so that the migration does not depend on the models of today
  class TemplateRecord < ApplicationRecord
    self.table_name = "sheet_templates"
  end

  class TableRecord < ApplicationRecord
    self.table_name = "game_tables"
  end

  ATTACK_MODES = {
    "blinded" => { "attacking" => "disadvantage", "attacked" => "advantage" },
    "invisible" => { "attacking" => "advantage", "attacked" => "disadvantage" },
    "paralyzed" => { "attacked" => "advantage" },
    "petrified" => { "attacked" => "advantage" },
    "poisoned" => { "attacking" => "disadvantage" },
    "prone" => { "attacking" => "disadvantage", "attacked" => "advantage", "attacked_from_afar" => "disadvantage" },
    "restrained" => { "attacking" => "disadvantage", "attacked" => "advantage" },
    "stunned" => { "attacked" => "advantage" },
    "unconscious" => { "attacked" => "advantage" }
  }.freeze
  RECKLESS_RULES = { "attack_modes" => { "attacking" => "advantage", "attacking_ability" => "strength",
                                         "attacked" => "advantage" },
                     "taken_with_feature" => "barbarian-reckless-attack", "ends_at_turn_start" => true }.freeze
  RECKLESS_TEXTS = {
    "Aveuglé" => { "label" => "Téméraire",
                   "description" => "Vous avez l'avantage à vos attaques de Force, et les attaques contre vous ont " \
                                    "l'avantage, jusqu'au début de votre prochain tour." },
    "Blinded" => { "label" => "Reckless",
                   "description" => "You have advantage on your Strength attacks, and attacks against you have " \
                                    "advantage, until the start of your next turn." }
  }.freeze
  NEEDED_MODES = %w[advantage disadvantage].freeze

  def up
    change_everywhere(adding: true)
  end

  def down
    change_everywhere(adding: false)
  end

  private

  def change_everywhere(adding:)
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
    return character_fields unless conditions.is_a?(Array) && conditions.all?(Hash) && modes?(character_fields)

    character_fields.merge("conditions" => adding ? with_attack_modes(conditions) : without_attack_modes(conditions))
  end

  def modes?(character_fields)
    keys = Array(character_fields.dig("dice_rolls", "modes")).filter_map { |mode| mode["key"] if mode.is_a?(Hash) }
    (NEEDED_MODES - keys).empty?
  end

  def with_attack_modes(conditions)
    changed = conditions.map do |condition|
      modes = ATTACK_MODES[condition["key"]]
      modes && !condition.key?("attack_modes") ? condition.merge("attack_modes" => modes) : condition
    end
    changed + [reckless_for(conditions)].compact
  end

  def reckless_for(conditions)
    return if conditions.any? { |condition| condition["key"] == "reckless" }

    texts = RECKLESS_TEXTS[conditions.find { |condition| condition["key"] == "blinded" }&.dig("label")]
    { "key" => "reckless", **texts, **RECKLESS_RULES } if texts
  end

  def without_attack_modes(conditions)
    conditions.reject { |condition| condition["key"] == "reckless" }.map do |condition|
      ATTACK_MODES.key?(condition["key"]) ? condition.except("attack_modes") : condition
    end
  end
end
