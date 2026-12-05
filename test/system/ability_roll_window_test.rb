require "application_system_test_case"

# « Lancer les dés » of the abilities, when the table rolls them: the dice roll in a window, then the results wait in
# the tray behind it (Anthony's request of 5 December)
class AbilityRollWindowTest < ApplicationSystemTestCase
  ABILITIES = %w[strength dexterity constitution intelligence wisdom charisma].map do |key|
    { "key" => key, "label" => key.capitalize, "type" => "ability", "min" => 1, "max" => 30,
      "modifier" => "half_above_ten", "section" => "Caractéristiques" }
  end.freeze
  ROLL_METHOD = { "type" => "roll", "label" => "Lancer de dés", "dice" => 4, "sides" => 6, "keep_highest" => 3,
                  "summary" => "4d6 par caractéristique, les 3 meilleurs dés gardés",
                  "help" => "4d6 par caractéristique, en gardant les 3 meilleurs." }.freeze

  setup do
    game_master = User.create!(email: "julien@example.com", username: "Julien", password: TEST_PASSWORD)
    User.create!(email: "player@example.com", username: "player", password: TEST_PASSWORD, locale: "fr")
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, template_snapshot: {
                                      "character_fields" => { "ability_methods" => [ROLL_METHOD],
                                                              "fields" => ABILITIES }
                                    })
    @game_table.participations.create!(user: game_master, role: :game_master)
    @game_table.participations.create!(user: User.find_by!(username: "player"), role: :player)
    sign_in_as_player
  end

  test "the dice of the abilities roll in a window, closed to place the results" do
    visit game_table_character_step_path(@game_table, "sheet")
    wait_for_controller("[data-controller~=ability-roll]", "ability-roll")

    click_on "Lancer les dés"

    within("dialog[open]", text: "Vos jets de caractéristiques") do
      assert_selector "[data-controller=dice-roll-animation]", count: 6
      assert_selector "[data-settled]", count: 6, wait: 6
      click_on "Placer mes résultats"
    end
    assert_no_selector "dialog"
    assert_selector "[data-ability-roll-target=results] button[data-kind=value]", count: 6
  end

  private

  def sign_in_as_player
    visit new_user_session_path
    fill_in "user_email", with: "player@example.com"
    fill_in "user_password", with: TEST_PASSWORD
    find("input[type=submit]").click
    assert_selector "#side-nav"
  end
end
