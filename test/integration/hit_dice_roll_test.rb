require "test_helper"

# The hit points of the levels after the first: the way the table picks (or leaves to the player), the hit dice rolled
# once on the step of the abilities (back to it), and a roll the table imposes required to go on and to finish
class HitDiceRollTest < ActionDispatch::IntegrationTest
  FIELDS = [
    { "key" => "class", "label" => "Classe", "type" => "choice", "section" => "Personnage",
      "options" => %w[Guerrier Magicien], "effects" => { "Guerrier" => { "hit_die" => 10 }, "Magicien" => { "hit_die" => 6 } } },
    { "key" => "constitution", "label" => "Constitution", "type" => "ability", "modifier" => "half_above_ten",
      "section" => "Caractéristiques" },
    { "key" => "level", "label" => "Niveau", "type" => "number", "min" => 1, "max" => 20, "section" => "Combat" },
    { "key" => "max_hp", "label" => "Points de vie", "type" => "computed", "rule" => "hit_points_by_level",
      "class_from" => "class", "level_from" => "level", "based_on" => "constitution", "section" => "Combat" },
    { "key" => "hp", "label" => "Points de vie", "type" => "resource", "at_creation" => false,
      "initial_from" => "max_hp", "section" => "Combat" }
  ].freeze
  METHODS = [{ "type" => "average", "label" => "Moyenne du dé de vie" },
             { "type" => "roll", "label" => "Lancer du dé de vie" }].freeze

  setup do
    game_master = User.create!(email: "julien@example.com", username: "Julien", password: TEST_PASSWORD, locale: "fr")
    @player = User.create!(email: "player@example.com", username: "player", password: TEST_PASSWORD, locale: "fr")
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, template_snapshot: {
                                      "character_fields" => { "hit_point_methods" => METHODS, "fields" => FIELDS }
                                    })
    @game_table.participations.create!(user: game_master, role: :game_master)
    participation = @game_table.participations.create!(user: @player, role: :player)
    @character = participation.create_character!(game_table: @game_table, name: "Aldric", status: "draft",
                                                 creation_step: "summary",
                                                 sheet: { "class" => "Guerrier", "constitution" => 14, "level" => 3 })
    sign_in @player
  end

  test "with the average, nothing to roll: the hit points count it" do
    get sheet_path

    assert_select "button", text: /Lancer les dés de vie/, count: 0
    assert_equal "28", max_hit_points
  end

  test "left to the player, the average counts until they roll once; the rolls stay" do
    @game_table.update!(hit_point_method_choice: "player_choice")
    get sheet_path
    assert_select "p", text: /comptent la moyenne/
    assert_select "button[name=roll_hit_dice]", text: /Lancer les dés de vie/

    roll_from_the_step
    assert_redirected_to sheet_path
    rolls = @character.reload.hit_point_rolls
    assert_equal [10, 2], [rolls["sides"], rolls["results"].size]
    assert_equal "roll", @character.hit_point_method
    assert_equal (12 + rolls["results"].sum { |roll| roll + 2 }).to_s, max_hit_points

    roll_from_the_step
    assert_response :not_found
    assert_equal rolls, @character.reload.hit_point_rolls
  end

  test "imposed by the table, the hit points wait for the roll, and the character cannot be finished without it" do
    @game_table.update!(hit_point_method_choice: "roll")
    assert_nil max_hit_points
    get sheet_path
    # The page's twin of the rule shows nothing either (computed_rules/hit_points_by_level.js)
    calculated = JSON.parse(css_select("[data-character-sheet-calculated-value]").first["data-character-sheet-calculated-value"])
    assert_equal "not_rolled", calculated["hit_point_rolls"]

    patch sheet_path, params: { character: { name: "Aldric", sheet: { class: "Guerrier", constitution: "14", level: "3" } } }
    assert_response :unprocessable_content
    assert_select "[data-controller=toast] p", text: "Lancez vos dés de vie avant de continuer."

    patch summary_path
    assert_response :unprocessable_content
    assert_predicate @character.reload, :draft?

    roll_from_the_step
    patch summary_path
    assert_predicate @character.reload, :complete?
    assert_equal @character.sheet["hp"]["max"].to_s, max_hit_points
  end

  test "the roll keeps first what the page holds: the hit points read the Constitution just placed" do
    @game_table.update!(hit_point_method_choice: "player_choice")
    patch sheet_path, params: { roll_hit_dice: "1",
                                character: { name: "Aldric", sheet: { class: "Guerrier", constitution: "18", level: "3" } } }

    assert_equal 18, @character.reload.sheet["constitution"]
    assert_equal (14 + @character.hit_point_rolls["results"].sum { |roll| roll + 4 }).to_s, max_hit_points
  end

  test "a roll holds while the class and the level stay" do
    @game_table.update!(hit_point_method_choice: "roll")
    @character.update!(hit_point_rolls: { "sides" => 10, "results" => [4, 5] })
    assert_equal [4, 5], @character.kept_hit_point_rolls

    @character.update!(sheet: @character.sheet.merge("level" => 4))
    assert_nil @character.kept_hit_point_rolls
  end

  test "a roll is never made again: back to a class rolled already, its rolls come back; a higher level rolls the rest" do
    @game_table.update!(hit_point_method_choice: "roll")
    roll_from_the_step
    fighter_rolls = @character.reload.hit_point_rolls["results"]

    roll_from_the_step(class_name: "Magicien")
    assert_response :redirect
    assert_equal 6, @character.reload.hit_point_rolls["sides"]

    roll_from_the_step
    assert_response :not_found
    assert_equal fighter_rolls, @character.reload.kept_hit_point_rolls

    roll_from_the_step(level: 4)
    assert_equal fighter_rolls, @character.reload.kept_hit_point_rolls.first(2)
    assert_equal 3, @character.kept_hit_point_rolls.size
  end

  test "a character done keeps its hit points when the table imposes the roll later" do
    @character.update!(status: "complete")
    assert_equal "28", max_hit_points

    @game_table.update!(hit_point_method_choice: "roll")
    assert_equal "28", max_hit_points
  end

  private

  # The button of the step: what the page holds is saved, then the server rolls
  def roll_from_the_step(class_name: "Guerrier", level: 3)
    patch sheet_path, params: { roll_hit_dice: "1", character: { name: "Aldric", sheet: { class: class_name,
                                                                                         constitution: "14",
                                                                                         level: level.to_s } } }
  end

  def sheet_path
    game_table_character_step_path(@game_table, "sheet")
  end

  def summary_path
    game_table_character_step_path(@game_table, "summary")
  end

  def max_hit_points
    @character.reload.computed_sheet_values[:values]["max_hp"]
  end
end
