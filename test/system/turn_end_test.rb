require "application_system_test_case"

# « Finir mon tour » on the turn card of a player (decisions of 3 December): it asks first only while something of the
# turn is left unused (the moves for now), then the turn goes to the next fighter
class TurnEndTest < ApplicationSystemTestCase
  setup do
    player = User.create!(email: "joueur@example.com", username: "joueur", password: TEST_PASSWORD, locale: "fr")
    master = User.create!(email: "maitre@example.com", username: "maitre", password: TEST_PASSWORD, locale: "fr")
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    sheet_template.character_fields["fields"] << { "key" => "speed", "label" => "Vitesse (m)", "type" => "number",
                                                   "step" => 0.5, "section" => "Classe" }
    sheet_template.character_fields["grid"] = { "cell_length" => 1.5, "unit" => "m", "speed_from" => "speed" }
    sheet_template.save!
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template:,
                                    template_snapshot: sheet_template.snapshot)
    @game_table.participations.create!(user: master, role: :game_master)
    aria = @game_table.participations.create!(user: player, role: :player)
                      .create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Aria",
                                         sheet: { "speed" => 4.5 })
    goblin = @game_table.characters.create!(kind: :monster, name: "Gobelin")
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    tavern = @game_table.game_maps.create!(name: "Taverne", columns: 10, rows: 10,
                                           layout: MapTemplate::BLANK_LAYOUT.merge("floors" => floors))
    BoardMapChanger.new(@game_table, tavern).call
    @aria_token = tavern.board_tokens.create!(character: aria, column: 1, row: 5, hidden: false, turn_position: 1)
    @goblin_token = tavern.board_tokens.create!(character: goblin, column: 8, row: 8, hidden: false, turn_position: 2)
    @game_table.create_turn_by_turn!(status: :running, with_initiative: false, current_board_token: @aria_token)
  end

  test "with moves left, « Fin de tour » asks first; cancelled, the turn stays" do
    open_room_as_player

    within("#game-room-player-turn-card") { click_on "Finir mon tour" }
    within("#confirm-dialog") do
      assert_text "Finir votre tour ?"
      click_on "Annuler"
    end

    assert_selector "#game-room-player-turn-card[data-player-turn-card=playing]"
    assert_equal @aria_token.id, @game_table.reload.turn_by_turn.current_board_token_id
  end

  test "with moves left and confirmed, the turn goes to the next fighter" do
    open_room_as_player

    within("#game-room-player-turn-card") { click_on "Finir mon tour" }
    within("#confirm-dialog") { click_on "Finir mon tour" }

    assert_selector "#game-room-player-turn-card[data-player-turn-card=waiting]"
    assert_equal @goblin_token.id, @game_table.reload.turn_by_turn.current_board_token_id
  end

  test "every move used, « Fin de tour » ends the turn at once" do
    @aria_token.update!(movement_spent: 3)
    open_room_as_player

    within("#game-room-player-turn-card") { click_on "Finir mon tour" }

    assert_selector "#game-room-player-turn-card[data-player-turn-card=waiting]"
    assert_no_selector "#confirm-dialog[open]"
    assert_equal @goblin_token.id, @game_table.reload.turn_by_turn.current_board_token_id
  end

  private

  def open_room_as_player
    visit new_user_session_path
    fill_in "user_email", with: "joueur@example.com"
    fill_in "user_password", with: TEST_PASSWORD
    find("input[type=submit]").click
    assert_selector "#side-nav"
    visit game_table_path(@game_table)
    assert_selector ":is(table-stream-source, turbo-cable-stream-source)[connected]", visible: false, count: 3
    wait_for_controller("#game-room-player-turn-card", "turn-end")
  end
end
