require "test_helper"

# A fighter out of the fight (a creature at 0 hit points, a player's character dead after its death saving throws)
# leaves the order of a turn by turn, the turn passing on if it was its own; healed, it joins again as a reinforcement
class TurnByTurnOutOfTheFightTest < ActiveSupport::TestCase
  FIELDS = { "fields" => [
    { "key" => "hp", "label" => "Points de vie", "type" => "resource", "receives_damage" => true },
    { "key" => "successes", "label" => "Réussites", "type" => "number", "internal" => true },
    { "key" => "failures", "label" => "Échecs", "type" => "number", "internal" => true }
  ] }.freeze
  DEATH_SAVES = { "label" => "Jets contre la mort", "sides" => 20, "success_from" => 10, "needed" => 3,
                  "successes_from" => "successes", "failures_from" => "failures" }.freeze

  setup do
    owner = User.create!(email: "maitre@example.com", username: "maitre", password: TEST_PASSWORD)
    sheet_template = SheetTemplate.create!(name: "Fantasy", locale: "fr", npc_fields: FIELDS,
                                           character_fields: FIELDS.merge("death_saves" => DEATH_SAVES))
    @game_table = GameTableCreator.new(user: owner, attributes: { name: "La Crypte" }, sheet_template:).call
    @wolf = @game_table.characters.create!(kind: :monster, name: "Loup", sheet: { "hp" => hit_points(5) })
    @goblin = @game_table.characters.create!(kind: :monster, name: "Gobelin", sheet: { "hp" => hit_points(7) })
    player = User.create!(email: "joueur@example.com", username: "joueur", password: TEST_PASSWORD)
    participation = @game_table.participations.create!(user: player, role: :player)
    @aria = participation.create_character!(game_table: @game_table, kind: :pc, name: "Aria",
                                            sheet: { "hp" => hit_points(4) })
    tavern = @game_table.game_maps.create!(name: "Taverne", columns: 10, rows: 10, layout: room_layout)
    BoardMapChanger.new(@game_table, tavern).call
    @wolf_token = tavern.board_tokens.create!(character: @wolf, column: 1, row: 1, hidden: false, turn_position: 0)
    @goblin_token = tavern.board_tokens.create!(character: @goblin, column: 2, row: 1, hidden: false, turn_position: 1)
    @aria_token = tavern.board_tokens.create!(character: @aria, column: 3, row: 1, hidden: false, turn_position: 2)
    @turn_by_turn = @game_table.create_turn_by_turn!(status: :running, current_board_token: @goblin_token)
  end

  test "a creature at 0 hit points on its turn leaves the order, the turn passes to the next fighter" do
    @goblin.change_hit_points(-7)
    @goblin.save!

    assert_nil @goblin_token.reload.turn_position
    assert_equal @aria_token, @turn_by_turn.reload.current_board_token
    assert_equal [@wolf_token, @aria_token], fighters
  end

  test "a creature healed joins the order again, after the one whose turn it is" do
    @wolf.update!(sheet: { "hp" => hit_points(5, current: 0) })
    assert_nil @wolf_token.reload.turn_position

    @wolf.update!(sheet: { "hp" => hit_points(5, current: 3) })

    assert_equal [@goblin_token, @wolf_token, @aria_token], fighters
  end

  test "a player's character at 0 hit points keeps its turn to roll its death saves, and leaves the order once dead" do
    @aria.update!(sheet: { "hp" => hit_points(4, current: 0) })
    assert_equal [@wolf_token, @goblin_token, @aria_token], fighters

    @aria.update!(sheet: @aria.sheet.merge("failures" => 3))

    assert_equal [@wolf_token, @goblin_token], fighters
  end

  test "a hidden creature healed stays out of the order" do
    @wolf.update!(sheet: { "hp" => hit_points(5, current: 0) })
    @wolf_token.update!(hidden: true)

    @wolf.update!(sheet: { "hp" => hit_points(5, current: 3) })

    assert_nil @wolf_token.reload.turn_position
  end

  private

  def fighters
    @game_table.board_game_map.board_tokens.where.not(turn_position: nil).reorder(:turn_position).to_a
  end

  def room_layout
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    MapTemplate::BLANK_LAYOUT.merge("floors" => floors)
  end

  def hit_points(max, current: max)
    { "current" => current, "max" => max }
  end
end
