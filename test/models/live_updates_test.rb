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

  test "a player who joins the table refreshes its game rooms" do
    assert_turbo_stream_broadcasts(@game_table, count: 1) do
      @game_table.participations.create!(user: @player, role: "player")
    end
  end

  test "an invitation accepted refreshes the game rooms and the bell of the player" do
    participation = @game_table.participations.create!(user: @player, role: "player", status: "pending")

    assert_turbo_stream_broadcasts(@game_table, count: 1) do
      assert_equal %w[load_frame table_changed],
                   capture_turbo_stream_broadcasts([@player, PersonalStream::NAME]) { participation.accepted! }
                     .pluck("action")
    end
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

  test "a table renamed shows on my tables of its players and in its game rooms" do
    @game_table.participations.create!(user: @player, role: "player")

    assert_turbo_stream_broadcasts(@game_table, count: 1) do
      broadcasts = capture_turbo_stream_broadcasts([@player, PersonalStream::NAME]) do
        @game_table.update!(name: "La Crypte oubliée")
      end
      assert_equal ["table_changed"], broadcasts.pluck("action")
    end
  end

  test "a rule changed refreshes the game rooms, not my tables" do
    @game_table.participations.create!(user: @player, role: "player")

    player_broadcasts = capture_turbo_stream_broadcasts([@player, PersonalStream::NAME]) do
      assert_turbo_stream_broadcasts(@game_table, count: 1) { @game_table.update!(encumbrance: true) }
    end

    assert_empty player_broadcasts
  end

  test "a friend request accepted reloads the friends of both" do
    friendship = Friendship.create!(requester: @game_master, addressee: @player)

    broadcasts = capture_turbo_stream_broadcasts([@game_master, PersonalStream::NAME]) { friendship.accepted! }

    assert_equal ["page_changed"], broadcasts.pluck("action")
    assert_equal "/settings/friends", broadcasts.first["path"]
  end

  test "a username changed shows in the game rooms and on my tables of the others" do
    @game_table.participations.create!(user: @player, role: "player")

    assert_turbo_stream_broadcasts(@game_table, count: 1) do
      broadcasts = capture_turbo_stream_broadcasts([@game_master, PersonalStream::NAME]) do
        @player.update!(username: "barde")
      end
      assert_equal ["table_changed"], broadcasts.pluck("action")
    end
  end
end
