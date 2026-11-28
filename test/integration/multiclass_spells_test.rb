require "test_helper"

# Multiclassing, second part (SRD 5.2.1): each class that casts spells prepares its spells as if it were the only one,
# the slots of the classes that count their levels are read in the multiclass table, the pact slots stay apart; the
# subclass of a class taken after the first one is picked at its own level in it; and with two unarmored defenses, the
# player keeps only one
class MulticlassSpellsTest < ActionDispatch::IntegrationTest
  setup do
    template_file = Rails.root.join("db/seeds/sheet_templates/heroic_fantasy.fr.json")
    template = SheetTemplate.find_or_create_by!(JSON.parse(template_file.read(encoding: "UTF-8")))
    Catalogs::Loader.new(Rails.root.join("db/seeds/catalogs/heroic_fantasy_spells.fr.json")).call
    @game_table = GameTable.new(name: "La Crypte", starting_level: 5, status: GameTable::READY_STATUS,
                                multiclassing: true)
    @game_table.use_sheet_template(template)
    @game_table.save!
    @player = User.create!(email: "player@example.com", username: "joueur", password: TEST_PASSWORD, locale: "fr")
    @participation = @game_table.participations.create!(user: @player, role: :player)
  end

  def create_character(first_class, multiclass_levels, level: 5, **sheet)
    @participation.create_character!(
      game_table: @game_table, kind: :pc, status: :complete, name: "Ysolde", multiclass_levels: multiclass_levels,
      sheet: { "class" => first_class, "level" => level, "strength" => 13, "dexterity" => 14, "constitution" => 14,
               "intelligence" => 14, "wisdom" => 14, "charisma" => 14,
               "hp" => { "current" => 30, "max" => 30 } }.merge(sheet)
    )
  end

  test "two classes that count their levels share the slots of the multiclass table" do
    character = create_character("Clerc", { "4" => "Magicien", "5" => "Magicien" })
    assert_equal [[1, 4], [2, 3], [3, 2]], character.spell_slots.counts, "caster level 3 + 2 = 5"
    assert_equal 1, character.spell_slot_pools.size
    character.destroy!

    paladin = create_character("Paladin", { "3" => "Ensorceleur" }, level: 3)
    assert_equal [[1, 3]], paladin.spell_slots.counts, "half of 2 paladin levels, plus 1: caster level 2"
  end

  test "the pact slots stay apart, each pool spent on its own" do
    character = create_character("Occultiste", { "3" => "Magicien" }, level: 3)
    pools = character.spell_slot_pools
    assert_equal [[nil, [[1, 2]]], ["Magicien", [[1, 2]]]], pools.map { |slots| [slots.pool, slots.counts] }
    assert pools.first.short_rest

    sign_in @player
    patch game_table_character_vital_spell_slot_path(@game_table, character, 1, pool: "Magicien"),
          params: { resource_change: "spend" }, as: :turbo_stream
    assert_response :success
    assert_equal({ "Magicien:1" => 1 }, character.reload.spell_slots_used)
    character.give_back_spell_slots(short_rest: true)
    assert_equal({ "Magicien:1" => 1 }, character.spell_slots_used, "a short rest gives back only the pact slots")
  end

  test "each class chooses its own spells, at its own level, and keeps them apart" do
    character = create_character("Clerc", { "4" => "Magicien", "5" => "Magicien" })
    by_class = character.spell_choices_by_class
    assert_equal [%w[Clerc 3], %w[Magicien 2]], by_class.map { |choices| [choices.class_option, choices.class_level.to_s] }

    cleric_cantrip = by_class.first.groups.first.spells.first.key
    character.choose_spells([cleric_cantrip])
    wizard_cantrip = by_class.last.groups.first.spells.first.key
    character.choose_spells([wizard_cantrip], class_option: "Magicien")
    assert_equal [[cleric_cantrip, nil], [wizard_cantrip, "Magicien"]],
                 character.spells.map { |spell| [spell["key"], spell["class"]] }
    assert character.valid?, character.errors.full_messages.to_sentence

    sign_in @player
    get edit_game_table_spell_choice_path(@game_table, class_option: "Magicien")
    assert_select "nav a[aria-current=page]", text: "Magicien"
    assert_select "nav a", text: "Clerc"
  end

  test "a class taken after the first one picks its subclass at its own level in it" do
    character = create_character("Guerrier", { "4" => "Magicien", "5" => "Magicien" }, level: 5)
    character.update!(level_up_to: 6, sheet: character.sheet.merge("subclass" => "Champion"))
    sign_in @player
    get new_game_table_level_up_path(@game_table, class_option: "Magicien")
    assert_select "select[name='level_up[subclass]'] option", text: "Évocateur"

    post game_table_level_up_path(@game_table),
         params: { level_up: { class_option: "Magicien", subclass: "Évocateur", hit_point_choice: "average" } },
         as: :turbo_stream
    character.reload
    assert_equal [6, "Champion", { "Magicien" => "Évocateur" }],
                 [character.sheet["level"], character.sheet["subclass"], character.multiclass_subclasses]
  end

  test "with two unarmored defenses, the player keeps the one they pick" do
    character = create_character("Barbare", { "2" => "Moine" }, level: 2, "constitution" => 16, "wisdom" => 12)
    assert character.chooses_unarmored_defense?
    assert_equal "15", character.armor_class_shown.to_s, "10 + DEX 2 + CON 3, the first one"

    sign_in @player
    patch game_table_character_vital_unarmored_defense_path(@game_table, character), params: { option: "Moine" },
                                                                                     as: :turbo_stream
    assert_response :success
    assert_equal ["Moine", "13"], [character.reload.unarmored_defense_from, character.armor_class_shown.to_s]

    patch game_table_character_vital_unarmored_defense_path(@game_table, character), params: { option: "Guerrier" },
                                                                                     as: :turbo_stream
    assert_response :unprocessable_content
  end
end
