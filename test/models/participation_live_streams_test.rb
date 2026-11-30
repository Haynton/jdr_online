require "test_helper"

# Someone who leaves a table stops hearing it: their connections are told to reconnect, a second later, and
# GameTableChannel refuses the table when they subscribe again
class ParticipationLiveStreamsTest < ActiveSupport::TestCase
  include ActionCable::TestHelper

  test "a player removed from a table has their connections reconnected" do
    game_master = User.create!(email: "gm@example.com", username: "maitre", password: TEST_PASSWORD)
    player = User.create!(email: "player@example.com", username: "joueur", password: TEST_PASSWORD)
    game_table = GameTableCreator.new(user: game_master, attributes: { name: "La Crypte" },
                                      sheet_template: SheetTemplate.create!(name: "Fantasy", locale: "fr")).call
    participation = game_table.participations.create!(user: player, role: "player")

    stream = "action_cable/#{player.to_gid_param}"
    participation.destroy
    assert_empty broadcasts(stream), "the message that sends them away leaves first (Participation::RECONNECTION_DELAY)"

    wait_for_broadcast_on(stream)
    assert_broadcast_on(stream, { type: "disconnect", reconnect: true })
  end

  private

  # The reconnection comes a second after the removal, from another thread
  def wait_for_broadcast_on(stream)
    deadline = Time.current + (Participation::RECONNECTION_DELAY + 2).seconds
    sleep 0.05 while broadcasts(stream).empty? && Time.current < deadline
  end
end
