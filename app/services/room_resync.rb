# What the game room shows someone, drawn again once their page is connected again after a lost connection
# (stream_resync_controller.js): each sender gives its own pieces
class RoomResync
  SENDERS = [TurnByTurns::StripSender, TurnByTurns::InitiativePromptsSender].freeze

  def initialize(game_room)
    @game_room = game_room
  end

  def call
    SENDERS.flat_map { |sender| sender.new(@game_room.game_table).current_streams(@game_room) }
  end
end
