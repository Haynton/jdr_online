# What the game room shows someone, drawn again once their page is connected again after a lost connection
# (stream_resync_controller.js): each sender gives its own pieces
class RoomResync
  SENDERS = [BoardMapChanger, BoardLayoutSender, BoardTokensSender, ChatFeedSender,
             TurnByTurns::StripSender, TurnByTurns::InitiativePromptsSender, CharacterValuesSender, InventorySender,
             LevelGrantSender, NpcListSender, PartySender, TableFaceSender, RollRequests::Screens,
             ReactionOffers::Screens, JukeboxSender].freeze
  SHOWN = %i[board_map chat_after].freeze

  def initialize(game_room, shown = {})
    @game_room = game_room
    @shown = shown
  end

  def call
    SENDERS.flat_map { |sender| sender.current_streams(@game_room, @shown) }
  end
end
