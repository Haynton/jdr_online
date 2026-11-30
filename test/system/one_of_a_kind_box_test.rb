require "application_system_test_case"

class OneOfAKindBoxTest < ApplicationSystemTestCase
  setup do
    User.create!(email: "maitre@example.com", username: "maitre", password: TEST_PASSWORD, locale: "fr")
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template:,
                                    template_snapshot: sheet_template.snapshot)
    @game_table.participations.create!(user: User.find_by(username: "maitre"), role: :game_master)
    @goblin = @game_table.characters.create!(kind: :monster, name: "Gobelin", visible_to_players: false)
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    tavern = @game_table.game_maps.create!(name: "Taverne", columns: 10, rows: 10,
                                           layout: MapTemplate::BLANK_LAYOUT.merge("floors" => floors))
    BoardMapChanger.new(@game_table, tavern).call
    @first = tavern.board_tokens.create!(character: @goblin, column: 1, row: 1)
    tavern.board_tokens.create!(character: @goblin, column: 2, row: 1)
  end

  test "ticking One of a kind, confirming, then saving keeps one token" do
    visit new_user_session_path
    fill_in "user_email", with: "maitre@example.com"
    fill_in "user_password", with: TEST_PASSWORD
    find("input[type=submit]").click
    assert_selector "#side-nav"
    visit game_table_preparation_path(@game_table, tab: "npcs")
    click_link "Gobelin"
    within("#npc-dialog") { find("input[type=checkbox][name='npc[one_of_a_kind]']").click }
    assert_selector "#confirm-dialog[open]"
    within("#confirm-dialog") { click_button "Retirer le jeton en trop" }
    assert_no_selector "#confirm-dialog[open]"
    assert find("input[type=checkbox][name='npc[one_of_a_kind]']").checked?, "box unticked after confirming"
    within("#npc-dialog") { click_button "Enregistrer" }
    assert_no_selector "#npc-dialog[open]"

    assert_predicate @goblin.reload, :one_of_a_kind?
    assert_equal [@first.id], @goblin.board_tokens.pluck(:id)
  end
end
