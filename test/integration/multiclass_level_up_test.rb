require "test_helper"

# Multiclassing (SRD 5.2.1, an optional rule the game master turns on): at a level gained, the player takes it in
# another class whose prerequisites they meet, and its own classes count apart: the hit die of each level, the features
# and resources of each class at its own level, the training it gains
class MulticlassLevelUpTest < ActionDispatch::IntegrationTest
  setup do
    template_file = Rails.root.join("db/seeds/sheet_templates/heroic_fantasy.fr.json")
    template = SheetTemplate.find_or_create_by!(JSON.parse(template_file.read(encoding: "UTF-8")))
    Catalogs::Loader.new(Rails.root.join("db/seeds/catalogs/heroic_fantasy_features.fr.json")).call
    @game_table = GameTable.new(name: "La Crypte", starting_level: 2, status: GameTable::READY_STATUS,
                                multiclassing: true)
    @game_table.use_sheet_template(template)
    @game_table.save!
    @player = User.create!(email: "player@example.com", username: "joueur", password: TEST_PASSWORD, locale: "fr")
    participation = @game_table.participations.create!(user: @player, role: :player)
    @character = participation.create_character!(
      game_table: @game_table, kind: :pc, status: :complete, name: "Brunhild", level_up_to: 3,
      sheet: { "class" => "Guerrier", "level" => 2, "strength" => 15, "dexterity" => 10, "constitution" => 14,
               "intelligence" => 13, "wisdom" => 10, "charisma" => 8, "hp" => { "current" => 20, "max" => 20 } }
    )
  end

  test "the player takes a level in a class whose prerequisites they meet, never in another" do
    sign_in @player
    get new_game_table_level_up_path(@game_table)
    assert_select "a[href=?]", new_game_table_level_up_path(@game_table, class_option: "Magicien"),
                  text: "Magicien · nouvelle classe"
    assert_select "a", text: "Paladin · nouvelle classe", count: 0
    assert_select "div", text: /Demande 13 en Force et en Charisme/

    post game_table_level_up_path(@game_table), params: { level_up: { class_option: "Paladin" } }
    assert_response :unprocessable_content
    assert_equal 3, @character.reload.level_up_to
    assert_equal({}, @character.multiclass_levels)
  end

  test "a level taken in another class counts with its own die, features and level" do
    sign_in @player
    get new_game_table_level_up_path(@game_table, class_option: "Magicien")
    assert_select "a[aria-current=true]", text: "Magicien · nouvelle classe"

    post game_table_level_up_path(@game_table), params: { level_up: { class_option: "Magicien" } }, as: :turbo_stream
    @character.reload
    assert_equal [3, { "3" => "Magicien" }], [@character.sheet["level"], @character.multiclass_levels]
    levels = @character.class_levels
    assert_equal [["Guerrier", 2], ["Magicien", 1]], levels.entries.map { |entry| [entry.option, entry.level] }
    assert_equal "2d10 + 1d6", @character.computed_sheet_values[:values]["hit_dice"]
    assert_equal 26, @character.sheet.dig("hp", "max"), "10 + 2, then 6 + 2 for the fighter, 4 + 2 for the wizard"
    assert_equal [10, 10, 6], @character.hit_dice_pool
    assert_equal 2, levels.first_class_level
  end

  test "without the rule, the level is always taken in its own class" do
    @game_table.update!(multiclassing: false)
    sign_in @player
    get new_game_table_level_up_path(@game_table)
    assert_select "a", text: "Magicien · nouvelle classe", count: 0

    post game_table_level_up_path(@game_table), params: { level_up: { class_option: "Magicien" } }
    assert_response :unprocessable_content
  end
end
