require "test_helper"

class TurnByTurnPlayerInitiativeTest < ActiveSupport::TestCase
  INITIATIVE = { "label" => "Initiative", "sides" => 20, "modifier_from" => "intelligence" }.freeze

  class DieOfTwelve
    def rand(_range)
      12
    end
  end

  setup do
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    sheet_template.character_fields["dice_rolls"] = { "initiative" => INITIATIVE }
    sheet_template.save!
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template:,
                                    template_snapshot: sheet_template.snapshot, manual_dice_rolls: true)
    player = User.create!(email: "joueur@example.com", username: "joueur", password: TEST_PASSWORD)
    @participation = @game_table.participations.create!(user: player, role: :player)
    @aria = @participation.create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Aria",
                                             sheet: { "intelligence" => 14 })
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    tavern = @game_table.game_maps.create!(name: "Taverne", columns: 10, rows: 10,
                                           layout: MapTemplate::BLANK_LAYOUT.merge("floors" => floors))
    BoardMapChanger.new(@game_table, tavern).call
    @aria_token = tavern.board_tokens.create!(character: @aria, column: 1, row: 1, hidden: false)
  end

  test "the server rolls the die of the template plus the modifier, saved on the token, written for the table" do
    start(with_initiative: true)

    roll_for_aria

    assert_equal 12 + @aria.computed_sheet_values[:modifiers]["intelligence"].to_i, @aria_token.reload.initiative
    line = @game_table.chat_messages.last
    assert_equal ["initiative_rolled", false], [line.event_key, line.game_master_only]
  end

  test "a die rolled for real is typed, the modifier added, the line says so" do
    start(with_initiative: true)

    roll_for_aria(typed_die: "17")

    assert_equal 17 + @aria.computed_sheet_values[:modifiers]["intelligence"].to_i, @aria_token.reload.initiative
    assert_equal "initiative_typed", @game_table.chat_messages.last.event_key
  end

  test "a typed die outside the faces of the die is refused" do
    start(with_initiative: true)

    %w[0 21 abc].each do |typed_die|
      assert_raises(TurnByTurns::PlayerInitiative::InvalidDie) { roll_for_aria(typed_die:) }
    end
    assert_nil @aria_token.reload.initiative
  end

  test "a typed die is refused where the game master does not allow dice typed by hand" do
    @game_table.update!(manual_dice_rolls: false)
    start(with_initiative: true)

    assert_raises(TurnByTurns::PlayerInitiative::TypedDieRefused) { roll_for_aria(typed_die: "17") }
    assert_nil @aria_token.reload.initiative
  end

  test "a player rolls once" do
    start(with_initiative: true)
    roll_for_aria

    assert_raises(TurnByTurns::PlayerInitiative::NotAwaited) { roll_for_aria }
  end

  test "no roll awaited: without initiative, once rolled, or without a token in the order" do
    start(with_initiative: false)
    assert_raises(TurnByTurns::PlayerInitiative::NotAwaited) { roll_for_aria }

    @game_table.turn_by_turn.update!(with_initiative: true, status: :running)
    @aria_token.update_columns(initiative: 12)
    assert_raises(TurnByTurns::PlayerInitiative::NotAwaited) { roll_for_aria }
    @aria_token.update_columns(initiative: nil)

    @game_table.turn_by_turn.update!(status: :preparing)
    @aria_token.update_columns(turn_position: nil)
    assert_raises(TurnByTurns::PlayerInitiative::NotAwaited) { roll_for_aria }
  end

  private

  def start(with_initiative:)
    TurnByTurns::Starter.new(@game_table.reload, with_initiative:).call
  end

  def roll_for_aria(typed_die: nil)
    TurnByTurns::PlayerInitiative.new(@participation.reload, typed_die:, random: DieOfTwelve.new).call
  end
end
