# The game room no longer finds the armour class, the class, the species and the values of a fight by their keys: each
# field says where it shows (its setting game_room, GameRoomPlaces; decision of 2 December). The templates of the game
# masters and the copies of the tables made before get the places the room gave these keys, so that nothing changes
# on their screens. A part that already places a field is left as it is
class MarkGameRoomFieldsInTemplates < ActiveRecord::Migration[8.1]
  # Plain records, so that the migration does not depend on the models of today
  class TemplateRecord < ApplicationRecord
    self.table_name = "sheet_templates"
  end

  class TableRecord < ApplicationRecord
    self.table_name = "game_tables"
  end

  # The keys the room read before, and the places they now take, by part of the template
  PLACES_BY_KEY = {
    "character_fields" => {
      "armor_class" => %w[defense], "class" => %w[subtitle], "species" => %w[subtitle],
      "initiative" => %w[quick_stat], "speed" => %w[quick_stat fighter_stat], "hit_dice" => %w[quick_stat],
      "proficiency_bonus" => %w[quick_stat], "spell_save_dc" => %w[spell_stat],
      "spell_attack_bonus" => %w[spell_stat]
    },
    "npc_fields" => { "armor_class" => %w[defense] }
  }.freeze
  # The passive perception of the quick sheet of the game master: 10 plus its bonus, for a bonus field only
  PASSIVE_BASE_BY_KEY = { "perception" => 10 }.freeze
  SETTINGS = %w[game_room passive_base].freeze

  def up
    TemplateRecord.find_each do |template|
      template.update_columns(character_fields: with_places(template.character_fields, "character_fields"),
                              npc_fields: with_places(template.npc_fields, "npc_fields"))
    end
    TableRecord.where.not(template_snapshot: nil).find_each do |game_table|
      game_table.update_columns(template_snapshot: snapshot_with_places(game_table.template_snapshot))
    end
  end

  def down
    TemplateRecord.find_each do |template|
      template.update_columns(character_fields: without_places(template.character_fields),
                              npc_fields: without_places(template.npc_fields))
    end
    TableRecord.where.not(template_snapshot: nil).find_each do |game_table|
      game_table.update_columns(template_snapshot: snapshot_without_places(game_table.template_snapshot))
    end
  end

  private

  def snapshot_with_places(snapshot)
    PLACES_BY_KEY.keys.reduce(snapshot.to_h) do |copy, part|
      copy.key?(part) ? copy.merge(part => with_places(copy[part], part)) : copy
    end
  end

  def snapshot_without_places(snapshot)
    PLACES_BY_KEY.keys.reduce(snapshot.to_h) do |copy, part|
      copy.key?(part) ? copy.merge(part => without_places(copy[part])) : copy
    end
  end

  def with_places(part_fields, part)
    fields = part_fields.to_h["fields"]
    return part_fields unless fields.is_a?(Array) && fields.none? { |field| field.key?("game_room") }

    part_fields.merge("fields" => fields.map { |field| field_with_places(field, part) })
  end

  def field_with_places(field, part)
    places = PLACES_BY_KEY[part][field["key"]]
    return field.merge("game_room" => places) if places
    return field unless part == "character_fields" && passive_bonus?(field)

    field.merge("game_room" => %w[fighter_stat], "passive_base" => PASSIVE_BASE_BY_KEY[field["key"]])
  end

  def passive_bonus?(field)
    PASSIVE_BASE_BY_KEY.key?(field["key"]) && field["type"] == "bonus"
  end

  def without_places(part_fields)
    fields = part_fields.to_h["fields"]
    return part_fields unless fields.is_a?(Array)

    part_fields.merge("fields" => fields.map { |field| field.except(*SETTINGS) })
  end
end
