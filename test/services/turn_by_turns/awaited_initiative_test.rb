require "test_helper"

# A roll arriving while the game master changes things: between finding the awaited token and saving its roll, the
# token may have been hidden or the turn by turn ended. The roll is then refused, never put back into the order
class TurnByTurnAwaitedInitiativeTest < ActiveSupport::TestCase
  setup do
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    sheet_template.character_fields["dice_rolls"] = { "initiative" => { "label" => "Initiative", "sides" => 20 } }
    sheet_template.save!
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template:,
                                    template_snapshot: sheet_template.snapshot)
    player = User.create!(email: "joueur@example.com", username: "joueur", password: TEST_PASSWORD)
    aria = @game_table.participations.create!(user: player, role: :player)
                      .create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Aria")
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    tavern = @game_table.game_maps.create!(name: "Taverne", columns: 10, rows: 10,
                                           layout: MapTemplate::BLANK_LAYOUT.merge("floors" => floors))
    BoardMapChanger.new(@game_table, tavern).call
    @aria_token = tavern.board_tokens.create!(character: aria, column: 1, row: 1, hidden: false)
    TurnByTurns::Starter.new(@game_table.reload, with_initiative: true).call
    @awaited = TurnByTurns::AwaitedInitiative.new(@game_table.reload)
    @token = @awaited.token_of(aria)
  end

  test "a roll is saved on the token still awaited" do
    assert @awaited.fill(@token, 14)

    assert_equal 14, @aria_token.reload.initiative
  end

  test "the token hidden meanwhile: the roll is refused, the token stays out of the order" do
    TurnByTurns::Visibility.new(@aria_token.reload).hide

    assert_not @awaited.fill(@token, 14)
    assert_equal [nil, nil], @aria_token.reload.values_at(:initiative, :turn_position)
  end

  test "the turn by turn ended meanwhile: the roll is refused, without an error" do
    TurnByTurn.find_by(game_table: @game_table).destroy!

    assert_not @awaited.fill(@token, 14)
    assert_nil @aria_token.reload.initiative
  end

  test "the token deleted meanwhile: the roll is refused, without an error" do
    BoardToken.where(id: @aria_token.id).delete_all

    assert_not @awaited.fill(@token, 14)
  end
end
