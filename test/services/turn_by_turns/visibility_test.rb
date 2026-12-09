require "test_helper"
require "turbo/broadcastable/test_helper"

class TurnByTurnVisibilityTest < ActiveSupport::TestCase
  include Turbo::Broadcastable::TestHelper

  INITIATIVE = { "label" => "Initiative", "sides" => 20, "modifier_from" => "intelligence" }.freeze

  class FixedDie
    def initialize(face)
      @face = face
    end

    def rand(_range)
      @face
    end
  end

  setup do
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    sheet_template.character_fields["dice_rolls"] = { "initiative" => INITIATIVE }
    sheet_template.save!
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template:,
                                    template_snapshot: sheet_template.snapshot, manual_dice_rolls: true)
    @wolf = @game_table.characters.create!(kind: :monster, name: "Loup")
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    @tavern = @game_table.game_maps.create!(name: "Taverne", columns: 10, rows: 10,
                                            layout: MapTemplate::BLANK_LAYOUT.merge("floors" => floors))
    BoardMapChanger.new(@game_table, @tavern).call
    @first, @second, @third = [18, 12, 6].each_with_index.map do |initiative, position|
      @tavern.board_tokens.create!(character: creature_like(@wolf), column: position, row: 1, hidden: false,
                                   initiative:, turn_position: position)
    end
    @reinforcement = @tavern.board_tokens.create!(character: creature_like(@wolf), column: 8, row: 8, hidden: true)
  end

  test "during the turns without initiative, a token shown plays right after the one whose turn it is" do
    running(with_initiative: false, current: @second)

    visibility(@reinforcement).show

    assert_equal [@first, @second, @reinforcement, @third], fighters
    assert_not @reinforcement.reload.hidden?
  end

  test "during the turns with initiative, a token shown rolls and slips among those who have not played yet" do
    running(with_initiative: true, current: @second)

    shown = visibility(@reinforcement, face: 20)
    shown.show

    assert shown.rolled?
    assert_equal [@first, @second, @reinforcement, @third], fighters, "never before the one whose turn it is"
  end

  test "a low roll of a reinforcement puts it after those who rolled higher, still this round" do
    running(with_initiative: true, current: @first)

    visibility(@reinforcement, face: 1).show

    assert_equal [@first, @second, @third, @reinforcement], fighters
  end

  test "the rule of initiative gone from the template, a reinforcement plays right after the one whose turn it is" do
    running(with_initiative: true, current: @second)
    @game_table.sheet_template.character_fields["dice_rolls"] = {}
    @game_table.sheet_template.save!

    shown = visibility(@reinforcement)
    shown.show

    assert_not shown.rolled?
    assert_nil @reinforcement.reload.initiative
    assert_equal [@first, @second, @reinforcement, @third], fighters
  end

  test "a token hidden during the turns leaves the order; if it was its turn, the turn passes on" do
    turn_by_turn = running(with_initiative: false, current: @second)

    visibility(@second).hide

    assert_equal [@first, @third], fighters
    assert_equal @third, turn_by_turn.reload.current_board_token
    assert @second.reload.hidden?
  end

  test "during the preparation, a token shown takes its place but stays hidden until ready" do
    @game_table.create_turn_by_turn!(with_initiative: false)

    visibility(@reinforcement).show

    assert_equal [@first, @second, @third, @reinforcement], fighters
    assert @reinforcement.reload.hidden?

    assert_equal [@reinforcement.character], TurnByTurns::Ready.new(@game_table.reload).call
    assert_not @reinforcement.reload.hidden?
  end

  test "a player's character put during the turns joins as a reinforcement" do
    player = User.create!(email: "joueur@example.com", username: "joueur", password: TEST_PASSWORD)
    aria = @game_table.participations.create!(user: player, role: :player)
                      .create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Aria")
    running(with_initiative: false, current: @first)
    aria_token = @tavern.board_tokens.create!(character: aria, column: 5, row: 5, hidden: false)

    visibility(aria_token).put

    assert_equal [@first, aria_token, @second, @third], fighters
  end

  test "a player's character put during a preparation with initiative waits for its player's roll, at the end" do
    player = User.create!(email: "joueur@example.com", username: "joueur", password: TEST_PASSWORD)
    aria = @game_table.participations.create!(user: player, role: :player)
                      .create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Aria")
    @game_table.create_turn_by_turn!(with_initiative: true)
    aria_token = @tavern.board_tokens.create!(character: aria, column: 5, row: 5, hidden: false)

    joined = visibility(aria_token)
    joined.put

    assert_not joined.rolled?
    assert_nil aria_token.reload.initiative
    assert_equal [@first, @second, @third, aria_token], fighters
  end

  test "a player's character put during the turns with initiative takes the turn once its player rolls" do
    player = User.create!(email: "joueur@example.com", username: "joueur", password: TEST_PASSWORD)
    participation = @game_table.participations.create!(user: player, role: :player)
    aria = participation.create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Aria")
    turn_by_turn = running(with_initiative: true, current: @second)
    aria_token = @tavern.board_tokens.create!(character: aria, column: 5, row: 5, hidden: false)

    joined = visibility(aria_token)
    joined.put
    assert_nil aria_token.reload.initiative

    TurnByTurns::PlayerInitiative.new(participation.reload, typed_die: 20).call
    assert_equal [@first, @second, aria_token, @third], fighters, "never before the one whose turn it is"
    TurnByTurns::NextTurn.new(@game_table.reload).call
    assert_equal aria_token, turn_by_turn.reload.current_board_token
  end

  test "the one whose turn it is hidden while a player's reinforcement awaits its roll: the turn never goes to it" do
    player = User.create!(email: "joueur@example.com", username: "joueur", password: TEST_PASSWORD)
    aria = @game_table.participations.create!(user: player, role: :player)
                      .create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Aria")
    turn_by_turn = running(with_initiative: true, current: @third)
    aria_token = @tavern.board_tokens.create!(character: aria, column: 5, row: 5, hidden: false)
    visibility(aria_token).put

    visibility(@third).hide

    assert_equal [@first, 2], [turn_by_turn.reload.current_board_token, turn_by_turn.round]
  end

  test "in one save of the map editor, the one whose turn it is hidden then a reinforcement shown: it plays next" do
    running(with_initiative: false, current: @first)

    BoardTokensEditor.new(@game_table, @tavern).call(shown: [{ "id" => @first.id, "hidden" => true },
                                                             { "id" => @reinforcement.id, "hidden" => false }])

    assert_equal [@second, @reinforcement, @third], fighters, "right after the one who plays now"
  end

  test "a token dragged in the map editor forgets the trail of its last walk" do
    @first.update_columns(last_walk: { "cells" => [[0, 0], [0, 1]], "cost" => 1 })

    BoardTokensEditor.new(@game_table, @tavern).call(moved: [{ "id" => @first.id, "column" => 5, "row" => 5 }])

    assert_nil @first.reload.last_walk, "its dotted trail no longer leads to it"
  end

  test "every fighter taken away in one save of the map editor: nobody plays, the round stays" do
    TurnByTurns::Order.new(@game_table).reorder([@second.id, @third.id, @first.id])
    turn_by_turn = running(with_initiative: false, current: @first)

    BoardTokensEditor.new(@game_table, @tavern).call(removed: [@first.id, @second.id, @third.id])

    assert_equal [nil, 1], [turn_by_turn.reload.current_board_token, turn_by_turn.round]
  end

  test "« Prêt » passing between the start of a show and its decision: the token is shown, the turns run" do
    @game_table.create_turn_by_turn!(with_initiative: false)
    showing = visibility(@reinforcement)

    TurnByTurns::Ready.new(@game_table.reload).call
    showing.show

    assert_not @reinforcement.reload.hidden?, "the turns run: the players see it at once"
    assert_includes fighters, @reinforcement
  end

  test "a player's token hidden during a turn by turn without initiative sends nothing to its player" do
    participation, aria_token = player_on_the_board
    @game_table.create_turn_by_turn!(with_initiative: false)
    visibility(aria_token).put

    assert_empty(capture_turbo_stream_broadcasts([@game_table, participation]) { visibility(aria_token).hide })
  end

  test "a player's token hidden before its awaited roll closes the window of its player" do
    participation, aria_token = player_on_the_board
    @game_table.create_turn_by_turn!(with_initiative: true)
    visibility(aria_token).put

    prompts = capture_turbo_stream_broadcasts([@game_table, participation]) { visibility(aria_token).hide }

    prompt = prompts.find { |stream| stream["target"] == GameRoomInitiativeHelper::INITIATIVE_PROMPT_ID }
    assert_nil prompt.at_css("dialog")
  end

  test "out of a turn by turn, showing a token only shows it" do
    visibility(@reinforcement).show

    assert_not @reinforcement.reload.hidden?
    assert_nil @reinforcement.turn_position
  end

  private

  def running(with_initiative:, current:)
    @game_table.create_turn_by_turn!(status: :running, with_initiative:, current_board_token: current)
  end

  def visibility(token, face: 10)
    TurnByTurns::Visibility.new(token.reload, random: FixedDie.new(face))
  end

  def fighters
    TurnByTurns::Order.new(@game_table.reload).fighters.to_a
  end

  def player_on_the_board
    player = User.create!(email: "joueur@example.com", username: "joueur", password: TEST_PASSWORD)
    participation = @game_table.participations.create!(user: player, role: :player, status: :accepted)
    aria = participation.create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Aria")
    [participation, @tavern.board_tokens.create!(character: aria, column: 5, row: 5, hidden: false)]
  end
end
