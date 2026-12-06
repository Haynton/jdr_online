require "test_helper"

# The panels of a player's sheet: the saving throws go into the tiles of the abilities (the section with one bonus per
# ability), the values of a fight beside the armour class, those of a caster apart for the panel « Sorts »
class PlayerSheetPanelsHelperTest < ActionView::TestCase
  include CharacterSheets::ValuesHelper
  include CombatQuickSheetHelper

  # A character that carries nothing too heavy (CharacterEncumbrance#encumbered_value_of: nil)
  SheetOwner = Struct.new(:sheet_fields, :sheet) do
    def id = 7

    def encumbered_value_of(_field) = nil
    def value_slowed_by_conditions(_field, value) = value
    def slowed_by_conditions?(_field) = false
  end

  ABILITIES = [{ "key" => "strength", "label" => "Force", "type" => "ability" },
               { "key" => "dexterity", "label" => "Dextérité", "type" => "ability" }].freeze
  FIELDS = ABILITIES + [
    { "key" => "strength_save", "label" => "Sauvegarde de Force", "type" => "bonus", "based_on" => "strength",
      "section" => "Jets de sauvegarde" },
    { "key" => "dexterity_save", "label" => "Sauvegarde de Dextérité", "type" => "bonus", "based_on" => "dexterity",
      "section" => "Jets de sauvegarde" },
    { "key" => "arcana", "label" => "Arcanes", "type" => "bonus", "based_on" => "dexterity",
      "section" => "Compétences" },
    { "key" => "stealth", "label" => "Discrétion", "type" => "bonus", "based_on" => "dexterity",
      "section" => "Compétences" },
    { "key" => "speed", "label" => "Vitesse (m)", "abbreviation" => "Vit. (m)", "type" => "number",
      "game_room" => %w[quick_stat fighter_stat] },
    { "key" => "proficiency_bonus", "label" => "Bonus de maîtrise", "type" => "computed",
      "game_room" => %w[quick_stat] },
    { "key" => "spell_save_dc", "label" => "DD des sorts", "type" => "computed", "game_room" => %w[spell_stat] },
    { "key" => "initiative", "label" => "Initiative", "type" => "computed" }
  ].freeze

  setup do
    @character = SheetOwner.new(FIELDS, { "strength_save" => true, "arcana" => true, "stealth" => false, "speed" => 9 })
    @sections = own_bonus_sections(@character)
  end

  test "the section with one bonus per ability goes into the tiles" do
    section, saves = own_tile_bonus_section(@sections, ABILITIES)

    assert_equal "Jets de sauvegarde", section
    assert_equal "strength_save", saves["strength"]["key"]
  end

  test "the values of a fight beside the armour class are those the template places there, none without a value" do
    stats = own_quick_stats(@character, { values: { "proficiency_bonus" => 2, "spell_save_dc" => nil,
                                                    "initiative" => 3 } })

    shown = stats.map { |stat| [stat[:short_label], stat[:value]] }

    assert_equal [["Vit. (m)", "9"], ["Bonus de maîtrise", "+2"]], shown
  end

  test "the values of a caster are apart, for the panel of the spells" do
    stats = own_quick_stats(@character, { values: { "spell_save_dc" => "13" } }, place: "spell_stat")

    assert_equal([["DD des sorts", "13"]], stats.map { |stat| [stat[:short_label], stat[:value]] })
  end

  test "the fields placed elsewhere in the room are left out of « Détails »" do
    assert_equal %w[speed proficiency_bonus spell_save_dc], own_keys_shown_elsewhere(@character)
  end
end
