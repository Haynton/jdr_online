require "test_helper"

class AbilityRollTest < ActionDispatch::IntegrationTest
  ABILITIES = %w[strength dexterity constitution].map do |key|
    { "key" => key, "label" => key.capitalize, "type" => "ability", "min" => 1, "max" => 30,
      "modifier" => "half_above_ten", "section" => "Caractéristiques" }
  end.freeze
  ROLL_METHOD = { "type" => "roll", "label" => "Lancer de dés", "dice" => 4, "sides" => 6, "keep_highest" => 3,
                  "help" => "4d6 par caractéristique, en gardant les 3 meilleurs." }.freeze

  setup do
    game_master = User.create!(email: "julien@example.com", username: "Julien", password: TEST_PASSWORD)
    @player = User.create!(email: "player@example.com", username: "player", password: TEST_PASSWORD, locale: "fr")
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, template_snapshot: {
                                      "character_fields" => {
                                        "ability_methods" => [ROLL_METHOD],
                                        "fields" => ABILITIES
                                      }
                                    })
    @game_table.participations.create!(user: game_master, role: :game_master)
    @game_table.participations.create!(user: @player, role: :player)
  end

  test "the server rolls one score per ability, with its dice" do
    sign_in @player
    post game_table_ability_roll_path(@game_table), as: :json

    results = response.parsed_body["results"]
    assert_equal 3, results.size
    results.each { |result| assert_equal result["kept"].sum, result["total"] }
  end

  test "the answer brings the window where the dice roll, one card per ability" do
    sign_in @player
    post game_table_ability_roll_path(@game_table), as: :json

    window = Nokogiri::HTML.fragment(response.parsed_body["window"])
    assert window.at_css("dialog[data-ability-roll-target=window]")
    assert_equal 3, window.css("[data-controller=dice-roll-animation]").size
    assert_equal 1, window.css("[data-dice-roll-animation-sound-url-value]").size
  end

  test "the sheet offers the roll, its method, and its results to place on each ability as tokens" do
    sign_in @player
    get game_table_character_step_path(@game_table, "sheet")

    assert_select "[data-controller~=ability-roll][data-ability-roll-url-value=?]",
                  game_table_ability_roll_path(@game_table)
    assert_select "button[data-action='ability-roll#roll']", text: /Lancer les dés/
    assert_select "p", text: /4d6 par caractéristique, en gardant les 3 meilleurs/
    assert_select "template[data-ability-roll-target=chipTemplate] button[data-kind=value]"
    assert_select "[data-ability-roll-target=results] span[aria-hidden=true]", count: 3, text: "?"
    assert_select "button[data-action='ability-tokens#startAgain']", count: 0
    assert_select "[data-ability-tokens-target=card] button[data-action~='ability-tokens#place']" \
                  "[data-take-back-label=?]", "Retirer de Strength"
    assert_select "[data-ability-tokens-target=card][data-score-input=character_sheet_strength] " \
                  "button[data-action~='ability-tokens#place'][aria-label=?][disabled]", "Poser sur Strength"
  end

  test "a table made before the ways keeps its dice roll" do
    @game_table.update!(template_snapshot: { "character_fields" => {
                          "ability_roll" => { "dice" => 4, "sides" => 6, "keep_highest" => 3 }, "fields" => ABILITIES
                        } })
    sign_in @player
    get game_table_character_step_path(@game_table, "sheet")

    assert_select "button[data-action='ability-roll#roll']", text: /Lancer les dés/
  end

  test "without a roll method in the template, there is nothing to roll" do
    @game_table.update!(template_snapshot: { "character_fields" => { "fields" => ABILITIES } })
    sign_in @player
    get game_table_character_step_path(@game_table, "sheet")
    assert_select "[data-controller~=ability-roll]", count: 0

    post game_table_ability_roll_path(@game_table), as: :json
    assert_response :not_found
  end

  test "only a player of the table rolls" do
    sign_in @game_table.participations.game_master.first.user
    post game_table_ability_roll_path(@game_table), as: :json

    assert_response :not_found
  end
end
