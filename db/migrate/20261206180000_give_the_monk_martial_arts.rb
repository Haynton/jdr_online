# The Martial Arts of the monk (Anthony's bug 11 of 6 December): the templates and the copies of the tables made before
# get the effect martial_arts on the class Moine (Monk), the one with unarmored_defense_without_shield. A class that
# already declares it is left as it is
class GiveTheMonkMartialArts < ActiveRecord::Migration[8.1]
  # Plain records, so that the migration does not depend on the models of today
  class TemplateRecord < ApplicationRecord
    self.table_name = "sheet_templates"
  end

  class TableRecord < ApplicationRecord
    self.table_name = "game_tables"
  end

  MONK_OPTIONS = %w[Moine Monk].freeze
  MARTIAL_ARTS = { "weapons" => %w[simple-weapons scimitars shortswords], "ability" => "dexterity",
                   "dice" => ([6] * 4) + ([8] * 6) + ([10] * 6) + ([12] * 4) }.freeze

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
    fields = character_fields.is_a?(Hash) && character_fields["fields"]
    return character_fields unless fields.is_a?(Array) && fields.all?(Hash)

    character_fields.merge("fields" => fields.map { |field| field_for(field, adding:) })
  end

  def field_for(field, adding:)
    effects = field["effects"]
    return field unless effects.is_a?(Hash)

    changed = effects.to_h { |option, option_effects| [option, effects_for(option, option_effects, adding:)] }
    field.merge("effects" => changed)
  end

  def effects_for(option, effects, adding:)
    return effects unless MONK_OPTIONS.include?(option) && effects.is_a?(Hash) &&
                          effects["unarmored_defense_without_shield"]
    return effects.except("martial_arts") unless adding

    effects.key?("martial_arts") ? effects : with_martial_arts(effects)
  end

  # After unarmored_defense_without_shield, as in the files of the templates
  def with_martial_arts(effects)
    effects.flat_map do |key, value|
      key == "unarmored_defense_without_shield" ? [[key, value], ["martial_arts", MARTIAL_ARTS]] : [[key, value]]
    end.to_h
  end
end
