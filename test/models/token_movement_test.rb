require "test_helper"

# How far a token moves on its turn (TokenMovement, decisions of 3 December): its speed, read in the field the grid of
# the template names, in whole cells; what it spent this turn; no limit without a speed
class TokenMovementTest < ActiveSupport::TestCase
  FIELDS = [
    { "key" => "strength", "label" => "Force", "type" => "ability", "modifier" => "half_above_ten",
      "section" => "Fiche" },
    { "key" => "size", "label" => "Taille", "type" => "choice", "options" => %w[Petite Moyenne], "section" => "Fiche" },
    { "key" => "speed", "label" => "Vitesse (m)", "type" => "number", "step" => 0.5, "section" => "Fiche" }
  ].freeze
  ENCUMBRANCE = { "label" => "Encombrement", "help" => "On porte sa Force × 7,5 kg.", "strength_from" => "strength",
                  "per_strength" => 7.5, "unit" => "kg", "size_from" => "size", "by_size" => { "Petite" => 1 },
                  "weight_from" => "weight", "speed_from" => "speed", "slowed_speed" => 1.5 }.freeze
  GRID = { "cell_length" => 1.5, "unit" => "m", "speed_from" => "speed", "npc_speed_from" => "speed" }.freeze

  setup do
    @template = SheetTemplate.create!(
      name: "Fantasy héroïque", locale: "fr",
      character_fields: { "fields" => FIELDS, "encumbrance" => ENCUMBRANCE, "grid" => GRID },
      npc_fields: { "fields" => [{ "key" => "speed", "label" => "Vitesse (m)", "type" => "number" }] },
      item_fields: { "fields" => [{ "key" => "weight", "label" => "Poids", "type" => "number" }] }
    )
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template: @template,
                                    template_snapshot: @template.snapshot)
    @tavern = @game_table.game_maps.create!(name: "Taverne", columns: 10, rows: 10,
                                            layout: MapTemplate::BLANK_LAYOUT.merge("floors" => room_floors))
  end

  test "a player's character walks its speed in whole cells, rounded down" do
    assert_equal 6, token_of(player_character("Aria", speed: 9)).allowance_cells
    assert_equal 7, token_of(player_character("Brunhild", speed: 10.5)).allowance_cells
    assert_equal 1, token_of(player_character("Cael", speed: 2)).allowance_cells
  end

  test "what it spent this turn comes off its speed, never under nothing" do
    token = token_of(player_character("Aria", speed: 9))

    token.spend_movement(4, next_diagonal_doubled: true)
    assert_equal 2, token.remaining_cells
    assert token.next_diagonal_doubled

    token.spend_movement(3, next_diagonal_doubled: false)
    assert_equal 0, token.remaining_cells
  end

  test "a character that carries too much walks the slowed speed of the template" do
    @game_table.update!(encumbrance: true)
    aria = player_character("Aria", speed: 9)
    aria.inventory_items.create!(key: "anvil", name: "Enclume", quantity: 5, properties: { "weight" => 20 })

    assert_equal 1, token_of(aria).allowance_cells
  end

  test "a companion walks the speed of its own sheet, read in the speed of an NPC" do
    aria = player_character("Aria", speed: 9)
    wolf = @game_table.characters.create!(kind: :companion, name: "Loup", owner_character: aria,
                                          one_of_a_kind: true, sheet: { "speed" => 12 })

    assert_equal 8, token_of(wolf).allowance_cells
  end

  test "nothing limits a token when the template names no speed, or its sheet has none" do
    @template.update!(character_fields: @template.character_fields.merge("grid" => GRID.except("speed_from")))
    assert_nil token_of(player_character("Aria", speed: 9)).allowance_cells

    @template.update!(character_fields: @template.character_fields.merge("grid" => GRID))
    unlimited = token_of(player_character("Brunhild", speed: nil))
    assert_nil unlimited.allowance_cells
    assert_nil unlimited.remaining_cells
  end

  test "the turn moved on after the page asked: the move of a player is refused, read again under the lock" do
    BoardMapChanger.new(@game_table, @tavern).call
    aria_token = token_of(player_character("Aria", speed: 9))
    goblin_token = token_of(@game_table.characters.create!(kind: :monster, name: "Gobelin"))
    @game_table.create_turn_by_turn!(status: :running, current_board_token: aria_token)
    assert aria_token.its_turn?
    TurnByTurn.where(game_table_id: @game_table.id).update_all(current_board_token_id: goblin_token.id)

    assert_nil aria_token.walk_as_a_player(2, 2)
    assert_equal [[0, 0], 0], [aria_token.reload.values_at(:column, :row), aria_token.movement_spent]
  end

  test "its speed is worked out once a token, the whole sheet with it when the weight counts; again once reloaded" do
    @game_table.update!(encumbrance: true)
    aria = player_character("Aria", speed: 9)
    aria.inventory_items.create!(key: "anvil", name: "Enclume", quantity: 5, properties: { "weight" => 20 })
    token = token_of(aria)
    sheets_worked_out = count_sheets_worked_out(token.character)

    assert_equal [1, 1, 1], [token.allowance_cells, token.allowance_cells, token.remaining_cells]
    assert_equal 1, sheets_worked_out.call
    aria.inventory_items.destroy_all
    assert_equal 6, token.reload.allowance_cells
  end

  private

  def player_character(name, speed:)
    player = User.create!(email: "#{name.downcase}@example.com", username: name.downcase, password: TEST_PASSWORD)
    participation = @game_table.participations.create!(user: player, role: :player)
    participation.create_character!(game_table: @game_table, kind: :pc, status: :complete, name:,
                                    sheet: { "strength" => 10, "size" => "Moyenne", "speed" => speed }.compact)
  end

  # How many times the sheet of the character is worked out (CharacterEncumbrance reads its Strength in it)
  def count_sheets_worked_out(character)
    count = 0
    character.define_singleton_method(:computed_sheet_values) do
      count += 1
      super()
    end
    -> { count }
  end

  def token_of(character)
    column = @tavern.board_tokens.count
    @tavern.board_tokens.create!(character:, column:, row: 0)
  end

  def room_floors
    (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
  end
end
