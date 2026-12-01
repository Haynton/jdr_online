require "application_system_test_case"

# A card of the abilities step touched again, with no token in hand, gives back what it holds (decision of 1 December:
# the players rather touch the ability again than "Start again", which took back every card)
class AbilityCardTakeBackTest < ApplicationSystemTestCase
  ABILITIES = %w[strength dexterity constitution].map do |key|
    { "key" => key, "label" => key.capitalize, "type" => "ability", "min" => 1, "max" => 30,
      "modifier" => "half_above_ten", "section" => "Caractéristiques" }
  end.freeze
  STANDARD_ARRAY = { "type" => "standard_array", "label" => "Tableau standard", "help" => "Placez 15, 12 et 8.",
                     "values" => [15, 12, 8] }.freeze

  setup do
    game_master = User.create!(email: "julien@example.com", username: "Julien", password: TEST_PASSWORD)
    player = User.create!(email: "player@example.com", username: "player", password: TEST_PASSWORD, locale: "fr")
    character_fields = { "ability_methods" => [STANDARD_ARRAY], "fields" => ABILITIES }
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS,
                                    template_snapshot: { "character_fields" => character_fields })
    @game_table.participations.create!(user: game_master, role: :game_master)
    @game_table.participations.create!(user: player, role: :player)
    visit new_user_session_path
    fill_in "user_email", with: player.email
    fill_in "user_password", with: TEST_PASSWORD
    find("input[type=submit]").click
    assert_selector "#side-nav"
  end

  test "a card touched again empties its score and gives its value back, the other cards keep theirs" do
    visit "/game_tables/#{@game_table.id}/character/steps/sheet"
    wait_for_controller("[data-controller~=ability-tokens]", "ability-tokens")
    assert_no_selector "button", text: "Recommencer"

    place(15, on: "Strength")
    place(12, on: "Dexterity")
    assert_field "character_sheet_strength", with: "15"

    find("button[aria-label='Retirer de Strength']").click

    assert_field "character_sheet_strength", with: ""
    assert_field "character_sheet_dexterity", with: "12"
    assert_selector "button[data-kind=value][data-total='15']:not([data-used])"
    assert_selector "button[aria-label='Poser sur Strength'][disabled]", visible: :all
  end

  private

  def place(value, on:)
    find("button[data-kind=value][data-total='#{value}']").click
    find("button[aria-label='Poser sur #{on}']").click
    assert_selector "button[aria-label='Retirer de #{on}']"
  end
end
