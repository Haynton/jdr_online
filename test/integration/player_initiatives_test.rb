require "test_helper"
require "turbo/broadcastable/test_helper"

class PlayerInitiativesTest < ActionDispatch::IntegrationTest
  include Turbo::Broadcastable::TestHelper

  INITIATIVE = { "label" => "Initiative", "sides" => 20, "modifier_from" => "intelligence" }.freeze

  setup do
    @game_master = create_user("maitre")
    @player = create_user("joueur")
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    sheet_template.character_fields["dice_rolls"] = { "initiative" => INITIATIVE }
    sheet_template.save!
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template:,
                                    template_snapshot: sheet_template.snapshot, manual_dice_rolls: true)
    @game_table.participations.create!(user: @game_master, role: :game_master)
    @participation = @game_table.participations.create!(user: @player, role: :player)
    aria = @participation.create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Aria")
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    @tavern = @game_table.game_maps.create!(name: "Taverne", columns: 10, rows: 10,
                                            layout: MapTemplate::BLANK_LAYOUT.merge("floors" => floors))
    BoardMapChanger.new(@game_table, @tavern).call
    @aria_token = @tavern.board_tokens.create!(character: aria, column: 1, row: 1, hidden: false)
  end

  test "the game master starting with initiative sends the prompt to the player, on their own stream" do
    sign_in @game_master

    own_stream = capture_turbo_stream_broadcasts([@game_table, @participation]) do
      post game_table_turn_by_turn_path(@game_table), params: { with_initiative: "true" }, as: :turbo_stream
    end

    prompt = own_stream.find { |stream| stream["target"] == GameRoomInitiativeHelper::INITIATIVE_PROMPT_ID }
    assert prompt.at_css("dialog")
    dice_initiative = own_stream.find { |stream| stream["target"] == GameRoomDiceHelper::INITIATIVE_ID }
    assert dice_initiative.at_css("button[name='dice_roll[initiative]']"), "the panel « Dés » offers the roll too"
  end

  test "an awaited player finds the prompt in the room, the game master never" do
    start_with_initiative

    sign_in @player
    get game_table_path(@game_table)
    assert_select "##{GameRoomInitiativeHelper::INITIATIVE_PROMPT_ID} dialog[data-controller=roll-request-prompt]" do
      assert_select "button", text: "Lancer le dé (d20)"
      assert_select "input[name='player_initiative[typed_die]'][min='1'][max='20']"
    end

    sign_in @game_master
    get game_table_path(@game_table)
    assert_select "##{GameRoomInitiativeHelper::INITIATIVE_PROMPT_ID}", count: 0
  end

  test "the player rolls with the server: the token gets its initiative, the window shows the die, on every page" do
    start_with_initiative
    sign_in @player

    own_stream = capture_turbo_stream_broadcasts([@game_table, @participation]) do
      post game_table_player_initiative_path(@game_table), as: :turbo_stream
    end

    total = @aria_token.reload.initiative
    assert total
    prompt = own_stream.find { |stream| stream["target"] == GameRoomInitiativeHelper::INITIATIVE_PROMPT_ID }
    assert prompt.at_css("dialog[data-roll-request-prompt-awaited-value=false]"), "the die on every tab and device"
    assert_select "turbo-stream[target=#{GameRoomInitiativeHelper::INITIATIVE_PROMPT_ID}] template dialog" do
      assert_select "[role=status]", text: /Total : #{total}\./
      assert_select "button[data-action='roll-request-prompt#close']", text: "Fermer"
      assert_select "form[action=?]", game_table_player_initiative_path(@game_table), count: 0
    end
    assert_select "turbo-stream[target=#{GameRoomDiceHelper::INITIATIVE_ID}] template" do
      assert_select "button[name='dice_roll[initiative]']", count: 0
    end

    get game_table_path(@game_table)
    assert_select "##{GameRoomInitiativeHelper::INITIATIVE_PROMPT_ID} dialog", count: 0
  end

  test "a player who rolls sends the strip to the game master at once, on the stream of the game master" do
    start_with_initiative
    sign_in @player

    assert_turbo_stream_broadcasts([@game_table, GameTableChannel::GAME_MASTER_AUDIENCE]) do
      post game_table_player_initiative_path(@game_table), as: :turbo_stream
    end
  end

  test "the player types the result of a real die" do
    start_with_initiative
    sign_in @player

    post game_table_player_initiative_path(@game_table), params: { player_initiative: { typed_die: "17" } },
                                                         as: :turbo_stream

    assert_equal 17, @aria_token.reload.initiative
    assert_equal "initiative_typed", @game_table.chat_messages.last.event_key
  end

  test "an empty or impossible die is refused, the prompt stays with its message" do
    start_with_initiative
    sign_in @player

    ["", "25"].each do |typed_die|
      post game_table_player_initiative_path(@game_table), params: { player_initiative: { typed_die: } },
                                                           as: :turbo_stream
      assert_response :unprocessable_content
      assert_select "input[aria-invalid=true]"
      assert_select "#initiative-prompt-error", text: "tapez un nombre entier de 1 à 20"
    end
    assert_nil @aria_token.reload.initiative
  end

  test "without dice typed by hand, the prompt offers the roll of the server alone" do
    @game_table.update!(manual_dice_rolls: false)
    start_with_initiative

    sign_in @player
    get game_table_path(@game_table)
    assert_select "##{GameRoomInitiativeHelper::INITIATIVE_PROMPT_ID} dialog" do
      assert_select "#initiative-prompt-intro", text: "Le MJ lance le tour par tour. Lancez votre dé ici."
      assert_select "button", text: "Lancer le dé (d20)"
      assert_select "input[name='player_initiative[typed_die]']", count: 0
    end
  end

  test "without dice typed by hand, a typed die is refused, the prompt comes back without its field" do
    @game_table.update!(manual_dice_rolls: false)
    start_with_initiative
    sign_in @player

    post game_table_player_initiative_path(@game_table), params: { player_initiative: { typed_die: "17" } },
                                                         as: :turbo_stream

    assert_response :unprocessable_content
    assert_nil @aria_token.reload.initiative
    assert_select "turbo-stream[target=#{GameRoomInitiativeHelper::INITIATIVE_PROMPT_ID}] template dialog" do
      assert_select "input[name='player_initiative[typed_die]']", count: 0
    end
  end

  test "nothing awaited any more (rolled elsewhere): the window closes, without an error; the game master: not found" do
    sign_in @player
    post game_table_player_initiative_path(@game_table), as: :turbo_stream
    assert_response :ok
    # A malformed request too: an error would be raised here
    post game_table_player_initiative_path(@game_table), params: { player_initiative: "20" }, as: :turbo_stream
    assert_select "turbo-stream[target=#{GameRoomInitiativeHelper::INITIATIVE_PROMPT_ID}] template dialog", count: 0

    start_with_initiative
    sign_in @game_master
    post game_table_player_initiative_path(@game_table), as: :turbo_stream
    assert_response :not_found
  end

  test "until « Prêt », a player's strip keeps the resting order and holds no creature, even in its HTML" do
    bob = create_user("bob")
    bob_participation = @game_table.participations.create!(user: bob, role: :player)
    bob_character = bob_participation.create_character!(game_table: @game_table, kind: :pc, status: :complete,
                                                        name: "Bob")
    @tavern.board_tokens.create!(character: bob_character, column: 2, row: 2, hidden: false)
    goblin = @game_table.characters.create!(kind: :monster, name: "Gobelin")
    @tavern.board_tokens.create!(character: goblin, column: 5, row: 5, hidden: false)
    start_with_initiative

    sign_in bob
    resting_order = strip_token_ids
    roll_for(resting_order.first, typed_die: "1")
    roll_for(resting_order.last, typed_die: "20")

    sign_in bob
    assert_equal resting_order, strip_token_ids, "the rolls do not move the portraits of the players"
    assert_select "#game-room-combat-strip li[data-side]:not([data-side=player])", count: 0

    TurnByTurns::Ready.new(@game_table.reload).call
    get game_table_path(@game_table)
    assert_equal resting_order.reverse, fight_order_player_token_ids, "after « Prêt », the order of the rolls"
    assert_select "#game-room-combat-strip [data-side]:not([data-side=player])", count: 1
  end

  test "the game master follows the initiatives of the players in a panel while they prepare, never the player" do
    start_with_initiative
    sign_in @game_master
    get game_table_path(@game_table)

    assert_select "section[data-initiative-tracker]" do
      assert_select "h2", text: "Initiative des joueurs"
      assert_select "p", text: "1 en attente"
      assert_select "li", text: /Aria\s+En attente/
      assert_select "form[action='#{game_table_players_initiatives_path(@game_table)}'] button", text: "Lancer pour eux"
    end
    sign_in @player
    get game_table_path(@game_table)
    assert_select "section[data-initiative-tracker]", count: 0
  end

  test "« Lancer pour eux » rolls for the players who wait; the turns still wait for « Prêt »" do
    start_with_initiative
    sign_in @game_master

    post game_table_players_initiatives_path(@game_table), as: :turbo_stream

    assert_response :success
    assert_not_nil @aria_token.reload.initiative
    assert_predicate @game_table.reload.turn_by_turn, :preparing?
    assert_select "section[data-initiative-tracker]" do
      assert_select "p", text: "Tout le monde a lancé"
      assert_select "li", text: /Aria\s+#{@aria_token.initiative}/
      assert_select "form[action='#{game_table_players_initiatives_path(@game_table)}']", count: 0
    end
  end

  test "once the turns run, or without a roll, no panel and nobody is rolled for" do
    TurnByTurns::Starter.new(@game_table.reload, with_initiative: false).call
    sign_in @game_master
    get game_table_path(@game_table)
    assert_select "section[data-initiative-tracker]", count: 0

    post game_table_players_initiatives_path(@game_table), as: :turbo_stream
    assert_nil @aria_token.reload.initiative
  end

  test "a player may not roll for the others" do
    start_with_initiative
    sign_in @player

    post game_table_players_initiatives_path(@game_table), as: :turbo_stream

    assert_response :not_found
    assert_nil @aria_token.reload.initiative
  end

  private

  def strip_token_ids
    get game_table_path(@game_table)
    css_select("#game-room-combat-strip [data-side=player][data-token-id]").map { |place| place["data-token-id"] }
  end

  # The strip turns around the card of the player (TurnCardsHelper): the order of the fight read back from its first
  def fight_order_player_token_ids
    strip = css_select("#game-room-combat-strip [data-first-group-key]").first
    places = css_select("#game-room-combat-strip [data-side][data-token-id]").to_a
    first_index = places.index { |place| group_key_of(place) == strip["data-first-group-key"] }
    places.rotate(first_index).select { |place| place["data-side"] == "player" }.map { |place| place["data-token-id"] }
  end

  def group_key_of(place)
    place["data-group-key"] || place.at_css("[data-group-key]")&.[]("data-group-key")
  end

  def roll_for(token_id, typed_die:)
    sign_in BoardToken.find(token_id).character.participation.user
    post game_table_player_initiative_path(@game_table), params: { player_initiative: { typed_die: } },
                                                         as: :turbo_stream
  end

  def start_with_initiative
    TurnByTurns::Starter.new(@game_table.reload, with_initiative: true).call
  end

  def create_user(username)
    User.create!(email: "#{username}@example.com", username:, password: TEST_PASSWORD, locale: "fr")
  end
end
