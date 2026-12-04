require "test_helper"
require Rails.root.join("db/migrate/20261202210149_mark_game_room_fields_in_templates")

# The templates and the copies of the tables made before the places of the game room (GameRoomPlaces) get the places
# the room gave their keys; a part that already places a field is left as it is
class MarkGameRoomFieldsInTemplatesTest < ActiveSupport::TestCase
  OLD_FIELDS = [
    { "key" => "class", "label" => "Classe", "type" => "choice" },
    { "key" => "armor_class", "label" => "Classe d'armure", "type" => "number" },
    { "key" => "speed", "label" => "Vitesse (m)", "type" => "number" },
    { "key" => "perception", "label" => "Perception", "type" => "bonus", "based_on" => "wisdom" },
    { "key" => "notes", "label" => "Notes", "type" => "text" }
  ].freeze

  setup do
    @game_table = GameTable.create!(name: "La Crypte")
  end

  test "an old copy gets the places its keys had in the room, the passive score of its perception" do
    @game_table.update_columns(template_snapshot: { "character_fields" => { "fields" => OLD_FIELDS },
                                                    "npc_fields" => { "fields" => OLD_FIELDS } })

    MarkGameRoomFieldsInTemplates.new.up

    character_places = places_of(@game_table.reload.template_snapshot["character_fields"]["fields"])
    assert_equal({ "class" => %w[subtitle], "armor_class" => %w[defense], "speed" => %w[quick_stat fighter_stat],
                   "perception" => %w[fighter_stat], "notes" => nil }, character_places)
    assert_equal 10, @game_table.character_sheet_fields.find { |field| field["key"] == "perception" }["passive_base"]
    assert_equal({ "class" => nil, "armor_class" => %w[defense], "speed" => nil, "perception" => nil, "notes" => nil },
                 places_of(@game_table.template_snapshot["npc_fields"]["fields"]))
  end

  test "a part that already places its fields is left as it is" do
    placed = [OLD_FIELDS.first.merge("game_room" => %w[subtitle])] + OLD_FIELDS.drop(1)
    @game_table.update_columns(template_snapshot: { "character_fields" => { "fields" => placed } })

    MarkGameRoomFieldsInTemplates.new.up

    assert_equal placed, @game_table.reload.character_sheet_fields
  end

  private

  def places_of(fields)
    fields.to_h { |field| [field["key"], field["game_room"]] }
  end
end
