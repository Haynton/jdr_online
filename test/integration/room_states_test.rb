require "test_helper"

# What the game room shows someone, asked again by their page after a lost connection: the strip, the window of the
# roll for a player, the initiative of the panel « Dés »
class RoomStatesTest < ActionDispatch::IntegrationTest
  setup do
    @game_master = create_user("maitre")
    @player = create_user("joueur")
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    sheet_template.character_fields["dice_rolls"] = { "initiative" => { "label" => "Initiative", "sides" => 20 } }
    sheet_template.save!
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template:,
                                    template_snapshot: sheet_template.snapshot)
    @game_table.participations.create!(user: @game_master, role: :game_master)
    aria = @game_table.participations.create!(user: @player, role: :player)
                      .create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Aria")
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    @tavern = @game_table.game_maps.create!(name: "Taverne", columns: 10, rows: 10,
                                            layout: MapTemplate::BLANK_LAYOUT.merge("floors" => floors))
    BoardMapChanger.new(@game_table, @tavern).call
    @tavern.board_tokens.create!(character: aria, column: 1, row: 1, hidden: false)
    TurnByTurns::Starter.new(@game_table.reload, with_initiative: true).call
  end

  test "a player gets their strip, the window of their roll still awaited and the initiative of « Dés »" do
    sign_in @player

    get game_table_room_state_path(@game_table), as: :turbo_stream

    assert_response :ok
    assert_select "turbo-stream[target=game-room-combat-strip] template [data-combat-strip-state-value=preparing]"
    assert_select "turbo-stream[target=#{GameRoomInitiativeHelper::INITIATIVE_PROMPT_ID}] template dialog"
    assert_select "turbo-stream[target=#{GameRoomDiceHelper::INITIATIVE_ID}]"
  end

  test "the game master gets their strip, never the window of a player" do
    sign_in @game_master

    get game_table_room_state_path(@game_table), as: :turbo_stream

    assert_select "turbo-stream[target=game-room-combat-strip] template [data-combat-strip-state-value=preparing]"
    assert_select "turbo-stream[target=#{GameRoomInitiativeHelper::INITIATIVE_PROMPT_ID}]", count: 0
  end

  test "someone who is not at the table gets nothing" do
    sign_in create_user("autre")

    get game_table_room_state_path(@game_table), as: :turbo_stream

    assert_response :not_found
  end

  test "a page that still shows the map of the board gets its drawing and its tokens, never the whole board" do
    sign_in @player

    get game_table_room_state_path(@game_table, board_map: @tavern.board_key), as: :turbo_stream

    assert_select "turbo-stream[target=#{BoardLayoutSender::PLAYER_LAYOUT_ID}]"
    assert_select "turbo-stream[target=#{BoardTokensSender::PLAYER_TOKENS_ID}]"
    assert_select "turbo-stream[target=#{BoardTokensSender::OWN_TOKENS_ID}]"
    assert_select "turbo-stream[target=#{BoardMapChanger::PLAYER_BOARD_ID}]", count: 0
  end

  test "the same map with another size gets the whole board: its drawing alone does not change the grid" do
    shown_key = @tavern.board_key
    @tavern.update!(columns: 12, rows: 14)
    sign_in @player

    get game_table_room_state_path(@game_table, board_map: shown_key), as: :turbo_stream

    assert_select "turbo-stream[target=#{BoardMapChanger::PLAYER_BOARD_ID}] template svg[viewBox='0 0 288 336']"
  end

  test "a page that shows another map, or none, gets the whole board" do
    sign_in @player

    get game_table_room_state_path(@game_table), as: :turbo_stream

    board = "turbo-stream[target=#{BoardMapChanger::PLAYER_BOARD_ID}]"
    assert_select "#{board} template svg[data-resync-value='#{@tavern.board_key}']"
  end

  test "a player never gets the pieces of the game master" do
    sign_in @player

    get game_table_room_state_path(@game_table), as: :turbo_stream

    [BoardMapChanger::GAME_MASTER_BOARD_ID, BoardLayoutSender::GAME_MASTER_LAYOUT_ID,
     BoardTokensSender::GAME_MASTER_TOKENS_ID].each do |target|
      assert_select "turbo-stream[target=#{target}]", count: 0
    end
  end

  test "the game master gets the drawing and the tokens of the game master, never the own tokens of a player" do
    sign_in @game_master

    get game_table_room_state_path(@game_table, board_map: @tavern.board_key), as: :turbo_stream

    assert_select "turbo-stream[target=#{BoardLayoutSender::GAME_MASTER_LAYOUT_ID}]"
    assert_select "turbo-stream[target=#{BoardTokensSender::GAME_MASTER_TOKENS_ID}]"
    assert_select "turbo-stream[target=#{BoardTokensSender::OWN_TOKENS_ID}]", count: 0
  end

  test "a map hidden from the players gives them an empty board, nor its drawing nor its tokens" do
    @game_table.update!(board_map_shown: false)
    sign_in @player

    get game_table_room_state_path(@game_table, board_map: @tavern.board_key), as: :turbo_stream

    assert_select "turbo-stream[target=#{BoardMapChanger::PLAYER_BOARD_ID}] template svg[data-resync-name]", count: 0
    assert_select "turbo-stream[target=#{BoardMapChanger::PLAYER_BOARD_ID}]"
    assert_select "turbo-stream[target=#{BoardLayoutSender::PLAYER_LAYOUT_ID}]", count: 0
    assert_select "turbo-stream[target=#{BoardTokensSender::PLAYER_TOKENS_ID}]", count: 0
  end

  test "the chat gets only the lines after the last one the page shows, in their order" do
    shown = ChatMessage.post(@game_table, @game_master, "La porte grince.")
    first_missed = ChatMessage.post(@game_table, @game_master, "Un bruit sourd.")
    second_missed = ChatMessage.post(@game_table, @player, "J'avance.")
    sign_in @player

    get game_table_room_state_path(@game_table, chat_after: shown.id), as: :turbo_stream

    appended = css_select("turbo-stream[action=append][target=#{ChatMessage::FEED_TARGET}] template li")
    assert_equal [first_missed.id, second_missed.id].map { |line| "chat_message_#{line}" }, appended.pluck("id")
  end

  test "a line the page shows is drawn again only once undone by the game master" do
    undone = ChatMessage.post(@game_table, @player, "Je triche.")
    kept = ChatMessage.post(@game_table, @player, "Je ne triche pas.")
    undone.update!(undone_at: Time.current)
    sign_in @player

    get game_table_room_state_path(@game_table, chat_after: kept.id), as: :turbo_stream

    assert_select "turbo-stream[action=replace][method=morph][target=chat_message_#{undone.id}]"
    assert_select "turbo-stream[target=chat_message_#{kept.id}]", count: 0
    assert_select "turbo-stream[action=append]", count: 0
  end

  test "a page without any line gets the whole feed" do
    line = ChatMessage.post(@game_table, @game_master, "Bienvenue.")
    sign_in @player

    get game_table_room_state_path(@game_table), as: :turbo_stream

    assert_select "turbo-stream[action=append] template li#chat_message_#{line.id}"
  end

  test "a player never gets a line for the game master only, nor a private message between two others" do
    @game_table.participations.create!(user: create_user("barde"), role: :player)
               .create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Lyra")
    hidden = ChatMessage.record_event(@game_table, :experience_given, game_master_only: true, character: "Aria",
                                                                      count: 300)
    whisper = ChatMessage.post(@game_table, @game_master, "/mp Lyra Un secret.")
    assert whisper.persisted?
    sign_in @player

    get game_table_room_state_path(@game_table), as: :turbo_stream

    assert_select "li#chat_message_#{hidden.id}", count: 0
    assert_select "li#chat_message_#{whisper.id}", count: 0
  end

  private

  def create_user(username)
    User.create!(email: "#{username}@example.com", username:, password: TEST_PASSWORD, locale: "fr")
  end
end
