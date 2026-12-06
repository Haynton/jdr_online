require "test_helper"

# The quick sheet of the game master reads the fields the template places in the room (GameRoomPlaces), never their
# keys: a template other than D&D fills it with its own fields
class CombatQuickSheetHelperTest < ActionView::TestCase
  include CharactersHelper
  include PlayerSheetPanelsHelper
  include CharacterSheets::ValuesHelper

  OneClass = Struct.new(:multiclassed?)
  Character = Struct.new(:sheet_fields, :sheet) do
    include CharacterEquipment

    def id = 3
    def kind = "pc"
    def class_levels = OneClass.new(false)
    def encumbered_value_of(_field) = nil
    def value_slowed_by_conditions(_field, value) = value
    def slowed_by_conditions?(_field) = false
  end
  Fighter = Struct.new(:character, :side)

  HORROR_FIELDS = [
    { "key" => "occupation", "label" => "Profession", "type" => "text", "game_room" => %w[subtitle] },
    { "key" => "armor", "label" => "Protection", "type" => "number", "game_room" => %w[defense] },
    { "key" => "level", "label" => "Niveau", "type" => "number", "from_table" => "starting_level" }
  ].freeze
  FANTASY_FIELDS = [
    { "key" => "speed", "label" => "Vitesse (m)", "abbreviation" => "Vit. (m)", "type" => "number",
      "game_room" => %w[quick_stat fighter_stat] },
    { "key" => "perception", "label" => "Perception", "type" => "bonus", "based_on" => "wisdom",
      "game_room" => %w[fighter_stat], "passive_base" => 10 },
    { "key" => "stealth", "label" => "Discrétion", "type" => "bonus", "based_on" => "dexterity" }
  ].freeze

  test "under the name, the fields the template places there, then what the table gives" do
    character = Character.new(HORROR_FIELDS, { "occupation" => "Journaliste", "armor" => 1, "level" => 2 })

    assert_equal "Journaliste · Niveau 2", combat_fighter_subtitle(Fighter.new(character, :player))
  end

  test "the gold box is named by the field placed there" do
    character = Character.new(HORROR_FIELDS, { "armor" => 1 })

    assert_equal "Protection", combat_defense_label(Fighter.new(character, :player))
    assert_equal "armor", character.defense_field["key"]
  end

  test "beside the gold box, the fields placed for the game master, a passive score as its base plus the bonus" do
    character = Character.new(FANTASY_FIELDS, { "speed" => 9 })
    computed = { values: { "perception" => 3, "stealth" => 5 } }

    stats = I18n.with_locale(:fr) do
      combat_player_stats(character, computed).map { |stat| [stat[:short_label], stat[:label], stat[:value]] }
    end

    # Under the passive number, « Passive » alone: the card has no room for the whole name
    assert_equal [["Vit. (m)", "Vitesse (m)", "9"], ["Passive", "Perception passive", 13]], stats
  end
end
