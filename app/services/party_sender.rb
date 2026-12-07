# Someone joins or leaves the table, or a player's character comes into the game: each room of the table gets the parts
# that show who plays (the strip of the fighters, the places of the video call, the people of the settings, the
# receivers of a gift), never a reload of the room
class PartySender
  # Who plays, and who is in the room (RoomPresences)
  def self.current_streams(game_room, _shown)
    markers = game_room.game_table.participations.accepted.flat_map do |participation|
      RoomPresences::PLACES.map do |place|
        { action: :replace, target: RoomPresences.marker_id(participation, place),
          partial: "game_rooms/presence_marker", locals: { participation:, place: } }
      end
    end
    [{ streams: "game_rooms/party_streams", locals: { game_room: } }, *markers]
  end

  # Read afresh: drawing the rooms loads the participations and their characters, never those of the caller
  def initialize(game_table)
    @game_table = GameTable.find(game_table.id)
  end

  def call
    TurnByTurns::StripSender.new(@game_table).to_everyone
    NpcListSender.new(@game_table).call
    @game_table.participations.accepted.includes(:user).find_each { |participation| send_to(participation) }
    @game_table.characters.pc.complete.find_each { |character| InventorySender.new(character).to_its_player }
  end

  private

  def send_to(participation)
    audience = participation.game_master? ? GameTableChannel::GAME_MASTER_AUDIENCE : participation
    game_room = GameRoom.new(participation)
    @game_table.in_its_language do
      streams = ApplicationController.render(partial: "game_rooms/party_streams", formats: [:turbo_stream],
                                             locals: { game_room: }, assigns: { game_room: })
      Turbo::StreamsChannel.broadcast_stream_to(@game_table, audience, content: streams)
    end
  end
end
