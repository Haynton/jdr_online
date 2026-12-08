require "application_system_test_case"

class TurnByTurnStartTest < ApplicationSystemTestCase
  setup do
    create_user("maitre")
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template:,
                                    template_snapshot: sheet_template.snapshot, locale: "fr")
    @game_table.participations.create!(user: User.find_by(username: "maitre"), role: :game_master)
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    tavern = @game_table.game_maps.create!(name: "Taverne", columns: 10, rows: 10,
                                           layout: MapTemplate::BLANK_LAYOUT.merge("floors" => floors))
    BoardMapChanger.new(@game_table, tavern).call
    @wolf = tavern.board_tokens.create!(character: @game_table.characters.create!(kind: :monster, name: "Loup"),
                                        column: 1, row: 4, hidden: false)
    @spider = tavern.board_tokens.create!(character: @game_table.characters.create!(kind: :monster, name: "Araignée"),
                                          column: 3, row: 4, hidden: true)
  end

  test "the game master chooses who fights in the window and starts the turns" do
    visit_room_as("maitre")
    find("[data-opens-start-turns]").click

    within("##{TurnStartsHelper::DIALOG_ID}") do
      assert_field "start-turns-creature-#{@wolf.id}", checked: true, visible: :all
      assert_field "start-turns-creature-#{@spider.id}", checked: false, visible: :all
      take_screenshot if ENV["START_TURNS_SCREENSHOT"]
      find("label", text: "Araignée").click
      find("[data-start-turns]").click
    end

    assert_selector "[data-combat-strip-state-value=preparing]"
    assert_equal [@wolf.id, @spider.id].sort, BoardToken.where(id: [@wolf.id, @spider.id]).where.not(turn_position: nil).pluck(:id).sort
  end

  def visit_room_as(username)
    visit new_user_session_path
    fill_in "user_email", with: "#{username}@example.com"
    fill_in "user_password", with: TEST_PASSWORD
    find("input[type=submit]").click
    assert_selector "#side-nav"
    visit game_table_path(@game_table)
    assert_selector ":is(table-stream-source, turbo-cable-stream-source)[connected]", visible: false, count: 3
  end

  def create_user(username)
    User.create!(email: "#{username}@example.com", username:, password: TEST_PASSWORD, locale: "fr")
  end
end
