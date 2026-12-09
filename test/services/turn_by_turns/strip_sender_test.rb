require "test_helper"
require "turbo/broadcastable/test_helper"

class TurnByTurnStripSenderTest < ActiveSupport::TestCase
  include Turbo::Broadcastable::TestHelper

  setup do
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template:,
                                    template_snapshot: sheet_template.snapshot)
    player = User.create!(email: "joueur@example.com", username: "joueur", password: TEST_PASSWORD, locale: "en")
    @participation = @game_table.participations.create!(user: player, role: :player)
    @participation.create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Aria")
    @game_table.create_turn_by_turn!(status: :running, round: 1, with_initiative: false)
  end

  test "a player gets the strip in the language of the table, not the one of their account" do
    @game_table.update_column(:locale, "fr")

    broadcasts = capture_turbo_stream_broadcasts([@game_table, @participation]) do
      TurnByTurns::StripSender.new(@game_table).to_players
    end

    assert_includes broadcasts.first.to_html, "Ordre des combattants"
  end

  test "the pictures of the strip sent live point to the site, never to the address of no request" do
    @participation.character.avatar.attach(io: file_fixture("map.png").open, filename: "aria.png",
                                           content_type: "image/png")

    broadcasts = capture_turbo_stream_broadcasts([@game_table, @participation]) do
      TurnByTurns::StripSender.new(@game_table).to_players
    end

    assert_includes broadcasts.first.to_html, "src=\"http://example.com/rails/active_storage/"
  end

  test "the strips of everyone read the tokens of the board once" do
    put_a_hidden_lurker_on_the_board
    second_player = User.create!(email: "joueuse@example.com", username: "joueuse", password: TEST_PASSWORD)
    @game_table.participations.create!(user: second_player, role: :player)
               .create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Brune")

    token_reads = count_queries_on("board_tokens") { TurnByTurns::StripSender.new(@game_table.reload).to_everyone }

    assert_equal 1, token_reads
  end

  test "a token hidden from the players stays out of their strips, drawn after the game master's by the same sender" do
    put_a_hidden_lurker_on_the_board

    sent_to_the_game_master = capture_turbo_stream_broadcasts([@game_table, GameTableChannel::GAME_MASTER_AUDIENCE]) do
      sent_to_the_player = capture_turbo_stream_broadcasts([@game_table, @participation]) do
        TurnByTurns::StripSender.new(@game_table.reload).to_everyone
      end
      assert_not_includes sent_to_the_player.first.to_html, "Rôdeur"
    end

    assert_includes sent_to_the_game_master.first.to_html, "Rôdeur"
  end

  test "out of a turn by turn, a change of the board reaches the strips of the players too" do
    @game_table.turn_by_turn.destroy!

    assert_turbo_stream_broadcasts([@game_table, @participation]) do
      TurnByTurns::StripSender.new(@game_table.reload).after_board_change
    end
  end

  test "a new turn: the row once to the whole table, the card only to those whose card changes" do
    put_a_hidden_lurker_on_the_board
    aria = BoardToken.find_by!(character: @participation.character)
    brune, cyr = %w[Brune Cyr].map { |name| player_with_a_token(name) }
    dana = add_player("Dana")
    [aria, brune, cyr].each_with_index { |token, index| token.update!(turn_position: index + 1) }
    # Putting a map on the board ends the turns: they start again on it
    @game_table.reload.create_turn_by_turn!(status: :running, round: 1, with_initiative: false,
                                            current_board_token: brune)

    sent = capture_new_turn(previous: aria, audiences: [@participation, brune, cyr, dana])

    assert_equal [TurnCardsHelper::PLAYER_ORDER_ID, TurnCardsHelper::WHO_PLAYS_ID], targets_of(sent[:table])
    assert_not_includes sent[:table].first.to_html, "Rôdeur"
    assert_includes sent[:table].last.to_html, "Brune"
    [@participation, brune, dana].each { |audience| assert_equal [TurnCardsHelper::PLAYER_MIDDLE_ID], targets_of(sent[audience]) }
    assert_empty sent[cyr], "a player who only waits keeps their card"
  end

  private

  # What each one heard while the turn was sent: the stream of the table, then each participation's own
  def capture_new_turn(previous:, audiences:)
    sent = {}
    sender = -> { TurnByTurns::StripSender.new(@game_table.reload).to_players_on_a_new_turn(previous:) }
    sent[:table] = capture_turbo_stream_broadcasts(@game_table) { listen(audiences, sent, sender) }
    sent
  end

  def listen(audiences, sent, sender)
    return sender.call if audiences.empty?

    audience, *others = audiences
    participation = audience.is_a?(BoardToken) ? audience.character.participation : audience
    sent[audience] = capture_turbo_stream_broadcasts([@game_table, participation]) { listen(others, sent, sender) }
  end

  def targets_of(streams)
    streams.map { |stream| stream["target"] }
  end

  def add_player(name)
    user = User.create!(email: "#{name.downcase}@example.com", username: name.downcase, password: TEST_PASSWORD)
    participation = @game_table.participations.create!(user:, role: :player)
    participation.create_character!(game_table: @game_table, kind: :pc, status: :complete, name:)
    participation
  end

  def player_with_a_token(name)
    character = add_player(name).character
    board_map = @game_table.board_map_seen_by(game_master: true)
    board_map.board_tokens.create!(character:, column: 2, row: name.length, hidden: false)
  end

  # A map on the board, shown to the players, with the token of Aria and a creature hidden from them
  def put_a_hidden_lurker_on_the_board
    game_master = User.create!(email: "maitre@example.com", username: "maitre", password: TEST_PASSWORD)
    @game_table.participations.create!(user: game_master, role: :game_master)
    crypt = @game_table.game_maps.create!(name: "Crypte", columns: 10, rows: 10, layout: open_floor)
    BoardMapChanger.new(@game_table, crypt).call
    @game_table.update_column(:board_map_shown, true)
    crypt.board_tokens.create!(character: @participation.character, column: 1, row: 1, hidden: false)
    lurker = @game_table.characters.create!(kind: :monster, name: "Rôdeur")
    crypt.board_tokens.create!(character: lurker, column: 5, row: 5, hidden: true)
  end

  def open_floor
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    MapTemplate::BLANK_LAYOUT.merge("floors" => floors)
  end

  def count_queries_on(table_name, &)
    count = 0
    counter = ->(*, payload) { count += 1 if !payload[:cached] && payload[:sql].match?(/FROM "#{table_name}"/) }
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record", &)
    count
  end
end
