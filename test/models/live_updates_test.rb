require "test_helper"
require "turbo/broadcastable/test_helper"

# What the others see without reloading their page (Anthony's reports of 30 November): a player who joins the table in
# the game room, an invitation or a friend request on the bell, a table left or changed
class LiveUpdatesTest < ActiveSupport::TestCase
  include Turbo::Broadcastable::TestHelper

  setup do
    @game_master = User.create!(email: "gm@example.com", username: "maitre", password: TEST_PASSWORD)
    @player = User.create!(email: "player@example.com", username: "joueur", password: TEST_PASSWORD)
    @game_table = GameTableCreator.new(user: @game_master, attributes: { name: "La Crypte" },
                                       sheet_template: SheetTemplate.create!(name: "Fantasy", locale: "fr")).call
    @game_table.update!(status: GameTable::READY_STATUS)
  end

  test "a player who joins the table shows in the game rooms, which never reload" do
    game_master_streams = capture_turbo_stream_broadcasts([@game_table, GameTableChannel::GAME_MASTER_AUDIENCE]) do
      assert_no_turbo_stream_broadcasts(@game_table) do
        @game_table.participations.create!(user: @player, role: "player")
      end
    end

    targets = game_master_streams.pluck("target")
    assert_includes targets, "game-room-combat-strip"
    assert_includes targets, "game-room-video-places"
    assert_includes targets, "game-room-settings-participants"
    places = game_master_streams.find { |stream| stream["target"] == "game-room-video-places" }
    assert_includes places.to_html, %(data-video-identity="participation-#{@player.participations.last.id}")
  end

  test "an invitation accepted shows in the game rooms and on the bell of the player" do
    participation = @game_table.participations.create!(user: @player, role: "player", status: "pending")

    player_streams = capture_turbo_stream_broadcasts([@game_table, participation]) do
      assert_equal %w[load_frame table_changed],
                   capture_turbo_stream_broadcasts([@player, PersonalStream::NAME]) { participation.accepted! }
                     .pluck("action")
    end
    assert_includes player_streams.pluck("target"), "game-room-video-places"
  end

  test "a player who leaves the table leaves the game rooms of the others" do
    participation = @game_table.participations.create!(user: @player, role: "player")

    game_master_streams = capture_turbo_stream_broadcasts([@game_table, GameTableChannel::GAME_MASTER_AUDIENCE]) do
      participation.destroy!
    end

    places = game_master_streams.find { |stream| stream["target"] == "game-room-video-places" }
    assert_not_includes places.to_html, "participation-#{participation.id}"
  end

  test "an invitation rings the bell of the invited player, not the game rooms" do
    room_broadcasts = capture_turbo_stream_broadcasts(@game_table) do
      assert_includes capture_turbo_stream_broadcasts([@player, PersonalStream::NAME]) {
        @game_table.participations.create!(user: @player, role: "player", status: "pending")
      }.pluck("action"), "load_frame"
    end

    assert_empty room_broadcasts
  end

  test "the bell reloads itself from the server" do
    broadcasts = capture_turbo_stream_broadcasts([@player, PersonalStream::NAME]) do
      NotificationsBell.ring(@player)
    end

    assert_equal "load_frame", broadcasts.first["action"]
    assert_equal "/notifications/bell", broadcasts.first["src"]
  end

  test "a friend request rings the bell of the addressee only, and reloads the friends of both" do
    requester_broadcasts = capture_turbo_stream_broadcasts([@game_master, PersonalStream::NAME]) do
      assert_equal %w[load_frame page_changed],
                   capture_turbo_stream_broadcasts([@player, PersonalStream::NAME]) {
                     Friendship.create!(requester: @game_master, addressee: @player)
                   }.pluck("action")
    end

    assert_equal ["page_changed"], requester_broadcasts.pluck("action")
  end

  test "a table finished shows its invitation to the players invited while it was prepared" do
    @game_table.update!(status: GameTable::DRAFT_STATUS)
    @game_table.participations.create!(user: @player, role: "player", status: "pending")

    broadcasts = capture_turbo_stream_broadcasts([@player, PersonalStream::NAME]) { @game_table.finish_creation! }

    assert_equal %w[load_frame table_changed], broadcasts.pluck("action")
  end

  test "an invitation answered tells the game master, whose pages of the table follow" do
    participation = @game_table.participations.create!(user: @player, role: "player", status: "pending")

    broadcasts = capture_turbo_stream_broadcasts([@game_master, PersonalStream::NAME]) { participation.accepted! }

    assert_equal ["table_changed"], broadcasts.pluck("action")
    assert_equal "/game_tables/#{@game_table.id}", broadcasts.first["table-path"]
  end

  test "a player removed by the game master is sent away from the pages of the table" do
    participation = @game_table.participations.create!(user: @player, role: "player")

    broadcasts = capture_turbo_stream_broadcasts([@player, PersonalStream::NAME]) { participation.destroy! }

    assert_equal ["table_left"], broadcasts.pluck("action")
    assert_equal "/game_tables", broadcasts.first["fallback-path"]
  end

  test "a table deleted sends everyone away, nothing else" do
    @game_table.participations.create!(user: @player, role: "player")

    player_broadcasts = capture_turbo_stream_broadcasts([@player, PersonalStream::NAME]) do
      assert_equal ["table_left"], capture_turbo_stream_broadcasts([@game_master, PersonalStream::NAME]) {
        @game_table.destroy!
      }.pluck("action")
    end

    assert_equal ["table_left"], player_broadcasts.pluck("action")
  end

  test "an invitation sent shows its card on my tables of the invited player" do
    broadcasts = capture_turbo_stream_broadcasts([@player, PersonalStream::NAME]) do
      @game_table.participations.create!(user: @player, role: "player", status: "pending")
    end

    assert_equal %w[load_frame table_changed], broadcasts.pluck("action")
  end

  test "a table renamed shows on my tables of its players, in its game rooms and its waiting page, never a refresh" do
    @game_table.participations.create!(user: @player, role: "player")

    table_broadcasts = []
    broadcasts = capture_turbo_stream_broadcasts([@player, PersonalStream::NAME]) do
      table_broadcasts = capture_turbo_stream_broadcasts(@game_table) { @game_table.update!(name: "La Crypte oubliée") }
    end

    assert_equal ["table_changed"], broadcasts.pluck("action")
    assert_not_includes table_broadcasts.pluck("action"), "refresh"
    assert_equal %w[game-room-name game-room-leave waiting-room-eyebrow waiting-room-title waiting-room-game-master],
                 table_broadcasts.pluck("target")
    leave_button = table_broadcasts.find { |stream| stream["target"] == "game-room-leave" }
    assert_includes leave_button.to_html, "La Crypte oubliée"
  end

  test "a catalogue changed loads again the panels of the game master that list it, never a refresh" do
    table_broadcasts = []
    game_master_broadcasts = capture_turbo_stream_broadcasts([@game_table, GameTableChannel::GAME_MASTER_AUDIENCE]) do
      table_broadcasts = capture_turbo_stream_broadcasts(@game_table) do
        @game_table.update!(disabled_catalog_keys: { "item" => ["torch"] })
      end
    end

    assert_empty table_broadcasts
    assert_equal %w[game-room-panel-items-content game-room-panel-reference-content],
                 game_master_broadcasts.pluck("target")
  end

  test "a rule played in the room sends the values of each character, never a refresh; my tables stay" do
    participation = @game_table.participations.create!(user: @player, role: "player")
    character = participation.create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Aria")

    table_broadcasts = []
    player_broadcasts = capture_turbo_stream_broadcasts([@player, PersonalStream::NAME]) do
      table_broadcasts = capture_turbo_stream_broadcasts(@game_table) { @game_table.update!(encumbrance: true) }
    end

    assert_not_includes table_broadcasts.pluck("action"), "refresh"
    assert_includes table_broadcasts.pluck("targets"), "#character-#{character.id}-armor-class"
    assert_empty player_broadcasts
  end

  test "a rule of the creation sends nothing to the game rooms" do
    assert_empty(capture_turbo_stream_broadcasts(@game_table) { @game_table.update!(starting_level: 3) })
  end

  test "a friend request accepted reloads the friends of both" do
    friendship = Friendship.create!(requester: @game_master, addressee: @player)

    broadcasts = capture_turbo_stream_broadcasts([@game_master, PersonalStream::NAME]) { friendship.accepted! }

    assert_equal ["page_changed"], broadcasts.pluck("action")
    assert_equal "/settings/friends", broadcasts.first["path"]
  end

  test "a username changed shows in the game rooms and on my tables of the others, never a refresh" do
    @game_table.participations.create!(user: @player, role: "player")

    game_master_streams = []
    broadcasts = capture_turbo_stream_broadcasts([@game_master, PersonalStream::NAME]) do
      game_master_streams = capture_turbo_stream_broadcasts([@game_table, GameTableChannel::GAME_MASTER_AUDIENCE]) do
        assert_no_turbo_stream_broadcasts(@game_table) { @player.update!(username: "barde") }
      end
    end

    assert_equal ["table_changed"], broadcasts.pluck("action")
    participants = game_master_streams.find { |stream| stream["target"] == "game-room-settings-participants" }
    assert_includes participants.to_html, "barde"
  end

  test "a game master renamed shows on the waiting page of their table" do
    table_broadcasts = capture_turbo_stream_broadcasts(@game_table) { @game_master.update!(username: "conteuse") }

    game_master_line = table_broadcasts.find { |stream| stream["target"] == "waiting-room-game-master" }
    assert_includes game_master_line.to_html, "conteuse"
  end
end
