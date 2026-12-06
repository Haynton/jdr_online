require "test_helper"
require "turbo/broadcastable/test_helper"

# The weight a player's character carries (decision of 29 November, SRD 5.2.1): the game master turns it on at the
# step Settings when the template says how it counts; in the game room, the inventory says how much is carried
# against what the Strength carries, and beyond it the speed drops to the slowed speed of the template
class EncumbranceTest < ActionDispatch::IntegrationTest
  include Turbo::Broadcastable::TestHelper

  FIELDS = [
    { "key" => "level", "label" => "Niveau", "type" => "number", "from_table" => "starting_level",
      "section" => "Fiche" },
    { "key" => "strength", "label" => "Force", "type" => "ability", "modifier" => "half_above_ten",
      "section" => "Fiche" },
    { "key" => "size", "label" => "Taille", "type" => "choice", "options" => %w[Petite Moyenne], "section" => "Fiche" },
    { "key" => "speed", "label" => "Vitesse (m)", "abbreviation" => "Vit.", "type" => "number", "step" => 0.5,
      "section" => "Fiche", "game_room" => %w[quick_stat] }
  ].freeze
  RULE = { "label" => "Encombrement", "help" => "On porte sa Force × 7,5 kg.", "strength_from" => "strength",
           "per_strength" => 7.5, "unit" => "kg", "size_from" => "size", "by_size" => { "Petite" => 1 },
           "weight_from" => "weight", "speed_from" => "speed", "slowed_speed" => 1.5 }.freeze

  setup do
    @game_master = create_user("maitre")
    @player = create_user("joueur")
    template = SheetTemplate.create!(name: "Fantasy héroïque", locale: "fr",
                                     character_fields: { "fields" => FIELDS, "encumbrance" => RULE },
                                     item_fields: { "fields" => [{ "key" => "weight", "label" => "Poids",
                                                                   "type" => "number", "step" => 0.001 }] })
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template: template,
                                    template_snapshot: template.snapshot)
    @game_table.participations.create!(user: @game_master, role: :game_master)
    participation = @game_table.participations.create!(user: @player, role: :player)
    @character = participation.create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Aria",
                                                 sheet: { "strength" => 10, "size" => "Moyenne", "speed" => 9 })
    @anvil = @character.inventory_items.create!(key: "anvil", name: "Enclume", quantity: 2,
                                                properties: { "weight" => 20 })
  end

  test "the game master turns the weight on in the window of the settings, off by default, in the words of the template" do
    sign_in @game_master
    get game_table_table_setting_path(@game_table, "game")

    assert_select "label[for=game_table_encumbrance]", text: "Encombrement"
    assert_select "#encumbrance-hint", text: "On porte sa Force × 7,5 kg."
    assert_select "input[type=checkbox][role=switch]#game_table_encumbrance:not([checked])"
    assert_select "#rules-encumbrance-label", count: 0

    patch game_table_table_setting_path(@game_table, "game"), params: { game_table: { encumbrance: "1" } }
    assert @game_table.reload.encumbrance
  end

  test "a template that says nothing of the weight does not ask it" do
    @game_table.sheet_template.update!(character_fields: { "fields" => FIELDS })
    @game_table.update!(template_snapshot: @game_table.sheet_template.snapshot)
    sign_in @game_master
    get game_table_table_setting_path(@game_table, "game")

    # The section « Partie » stays, for the dice typed by hand (every template), without a line for the weight
    assert_response :success
    assert_select "#game_table_encumbrance", count: 0
    assert_select "#game_table_manual_dice_rolls"
  end

  test "off, the inventory says nothing of the weight and the speed stays" do
    sign_in @player
    get game_table_path(@game_table)

    assert_select "#game-room-inventory", text: /Enclume/
    assert_select "#game-room-inventory", text: /Poids porté/, count: 0
    assert_select "#character-#{@character.id}-stat-speed dd.text-ink", text: "9"
  end

  test "on, the inventory says the weight carried against what the Strength carries" do
    @game_table.update!(encumbrance: true)
    sign_in @player
    get game_table_path(@game_table)

    assert_select "#game-room-inventory p.text-ink", text: "40 sur 75 kg"
    assert_select "#game-room-inventory", text: /Trop chargé/, count: 0
    assert_select "#character-#{@character.id}-stat-speed dd.text-ink", text: "9"
  end

  test "beyond what the Strength carries, the weight is red and the speed drops to the slowed speed" do
    @game_table.update!(encumbrance: true)
    @anvil.update!(quantity: 4)
    sign_in @player
    get game_table_path(@game_table)

    assert_select "#game-room-inventory p.text-error-ink", text: "80 sur 75 kg"
    assert_select "#game-room-inventory", text: /Trop chargé : la vitesse est ralentie/
    assert_select "#character-#{@character.id}-stat-speed-value.text-error-ink[data-slowed]", text: "1,5"
    # Said to screen readers in the language of the reader, shown by the CSS when the value is slowed
    assert_select "#character-#{@character.id}-stat-speed dd.sr-only", text: "ralentie par le poids porté"
    assert_equal 9, @character.reload.sheet["speed"]
  end

  test "an item taken away sends the speed again to the table, a number without a translated text" do
    @game_table.update!(encumbrance: true)
    @anvil.update!(quantity: 4)
    sign_in @player

    delete game_table_inventory_item_path(@game_table, @anvil), as: :turbo_stream

    assert_select "turbo-stream[action=replace][targets='#character-#{@character.id}-stat-speed-value']" do
      assert_select "dd.text-ink:not([data-slowed])", text: "9"
    end
    assert_select "turbo-stream[action=replace][target=game-room-inventory]", text: /60 sur 75 kg/
  end

  test "a character carries as the template says for its size, a size it does not name as a medium one" do
    @game_table.update!(encumbrance: true)
    half_for_small = RULE.merge("by_size" => { "Petite" => 0.5 })
    @game_table.sheet_template.update!(character_fields: { "fields" => FIELDS, "encumbrance" => half_for_small })
    @character.update!(sheet: @character.sheet.merge("size" => "Petite"))

    assert_in_delta 37.5, @character.reload.carrying_capacity
    assert_predicate @character, :encumbered?

    @character.update!(sheet: @character.sheet.merge("size" => "Moyenne"))
    assert_in_delta 75, @character.carrying_capacity
    assert_not @character.encumbered?
  end

  test "on its turn, an item taken away sends what is left of its moves to the player and to the game master" do
    @game_table.update!(encumbrance: true)
    @anvil.update!(quantity: 4)
    aria_token = start_the_turns_on_the_board

    player_streams = capture_turbo_stream_broadcasts([@game_table, @character.participation]) do
      game_master_streams = capture_turbo_stream_broadcasts([@game_table, GameTableChannel::GAME_MASTER_AUDIENCE]) do
        sign_in @player
        delete game_table_inventory_item_path(@game_table, @anvil), as: :turbo_stream
      end
      assert_includes movement_sent(game_master_streams, aria_token), "9 m sur 9 m"
    end
    assert_includes movement_sent(player_streams, aria_token), "9 m sur 9 m"
  end

  test "out of its turn, an item taken away sends no moves" do
    @game_table.update!(encumbrance: true)
    aria_token = start_the_turns_on_the_board
    goblin = @game_table.characters.create!(kind: :monster, name: "Gobelin")
    @game_table.turn_by_turn.update!(current_board_token: aria_token.game_map.board_tokens.create!(character: goblin,
                                                                                                    column: 5, row: 5))

    streams = capture_turbo_stream_broadcasts([@game_table, GameTableChannel::GAME_MASTER_AUDIENCE]) do
      sign_in @player
      delete game_table_inventory_item_path(@game_table, @anvil), as: :turbo_stream
    end
    assert_nil movement_sent(streams, aria_token)
  end

  private

  # The speed of the template counted on a board of 10 × 10, Aria on it and on her turn
  def start_the_turns_on_the_board
    template = @game_table.sheet_template
    template.update!(character_fields: template.character_fields.merge(
      "grid" => { "cell_length" => 1.5, "unit" => "m", "speed_from" => "speed" }
    ))
    @game_table.update!(template_snapshot: template.snapshot)
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    tavern = @game_table.game_maps.create!(name: "Taverne", columns: 10, rows: 10,
                                           layout: MapTemplate::BLANK_LAYOUT.merge("floors" => floors))
    BoardMapChanger.new(@game_table, tavern).call
    aria_token = tavern.board_tokens.create!(character: @character, column: 1, row: 1, hidden: false)
    @game_table.create_turn_by_turn!(status: :running, current_board_token: aria_token)
    aria_token
  end

  def movement_sent(streams, token)
    streams.find { |stream| stream["target"] == "turn-movement-#{token.id}" }&.to_html
  end

  def create_user(username)
    User.create!(email: "#{username}@example.com", username: username, password: TEST_PASSWORD, locale: "fr")
  end
end
