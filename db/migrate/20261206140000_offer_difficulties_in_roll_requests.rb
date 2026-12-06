# « Demander un jet » offers the difficulties of the table (RollRequests::Difficulties): the fields placed
# roll_difficulty, and what the texts of the creatures write after dice_rolls.checks.difficulty_mark. The templates and
# the copies of the tables made before get them: the save DCs placed, and the mark read in the abbreviation of the
# feature save DC (« DD », « DC »). A part that already declares them is left as it is
class OfferDifficultiesInRollRequests < ActiveRecord::Migration[8.1]
  # Plain records, so that the migration does not depend on the models of today
  class TemplateRecord < ApplicationRecord
    self.table_name = "sheet_templates"
  end

  class TableRecord < ApplicationRecord
    self.table_name = "game_tables"
  end

  PLACE = "roll_difficulty".freeze
  DIFFICULTY_KEYS = %w[spell_save_dc feature_save_dc].freeze
  MARK_KEY = "feature_save_dc".freeze

  def up
    change_everywhere { |character_fields| with_difficulties(character_fields) }
  end

  def down
    change_everywhere { |character_fields| without_difficulties(character_fields) }
  end

  private

  def change_everywhere(&change)
    TemplateRecord.find_each do |template|
      template.update_columns(character_fields: change.call(template.character_fields))
    end
    TableRecord.where.not(template_snapshot: nil).find_each do |game_table|
      game_table.update_columns(template_snapshot: snapshot_with(game_table.template_snapshot, &change))
    end
  end

  def snapshot_with(snapshot)
    copy = snapshot.to_h
    copy.key?("character_fields") ? copy.merge("character_fields" => yield(copy["character_fields"])) : copy
  end

  def with_difficulties(character_fields)
    fields = character_fields.to_h["fields"]
    return character_fields unless fields.is_a?(Array)

    with_mark(character_fields.merge("fields" => fields.map { |field| field_with_place(field) }), fields)
  end

  def field_with_place(field)
    places = field["game_room"]
    return field unless DIFFICULTY_KEYS.include?(field["key"]) && places.is_a?(Array) && places.exclude?(PLACE)

    field.merge("game_room" => places + [PLACE])
  end

  def with_mark(character_fields, fields)
    checks = character_fields.dig("dice_rolls", "checks")
    mark = fields.find { |field| field["key"] == MARK_KEY }&.dig("abbreviation")
    return character_fields if !checks.is_a?(Hash) || checks.key?("difficulty_mark") || mark.blank?

    dice_rolls = character_fields["dice_rolls"]
    character_fields.merge("dice_rolls" => dice_rolls.merge("checks" => checks.merge("difficulty_mark" => mark)))
  end

  def without_difficulties(character_fields)
    fields = character_fields.to_h["fields"]
    return character_fields unless fields.is_a?(Array)

    without_places = fields.map do |field|
      field["game_room"].is_a?(Array) ? field.merge("game_room" => field["game_room"] - [PLACE]) : field
    end
    checks = character_fields.dig("dice_rolls", "checks")
    restored = character_fields.merge("fields" => without_places)
    return restored unless checks.is_a?(Hash)

    restored.merge("dice_rolls" => restored["dice_rolls"].merge("checks" => checks.except("difficulty_mark")))
  end
end
