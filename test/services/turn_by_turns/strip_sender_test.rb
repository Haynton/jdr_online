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

    assert_includes broadcasts.first.to_html, "Hors combat"
  end

  test "the pictures of the strip sent live point to the site, never to the address of no request" do
    @participation.character.avatar.attach(io: file_fixture("map.png").open, filename: "aria.png",
                                           content_type: "image/png")

    broadcasts = capture_turbo_stream_broadcasts([@game_table, @participation]) do
      TurnByTurns::StripSender.new(@game_table).to_players
    end

    assert_includes broadcasts.first.to_html, "src=\"http://example.com/rails/active_storage/"
  end

  test "out of a turn by turn, a change of the board reaches the strips of the players too" do
    @game_table.turn_by_turn.destroy!

    assert_turbo_stream_broadcasts([@game_table, @participation]) do
      TurnByTurns::StripSender.new(@game_table.reload).after_board_change
    end
  end
end
