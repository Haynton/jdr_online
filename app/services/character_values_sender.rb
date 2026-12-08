# The values of a player's character drawn again for the whole table (game_tables/character_vitals/_streams), from
# outside a request of its player: a rule of the table changed (TableBroadcasts#show_the_rules_in_play); its turn card
# to its player (TurnByTurns::TurnCardSender)
class CharacterValuesSender
  # The values of every player's character, as the whole table sees them (RoomResync)
  def self.current_streams(game_room, _shown)
    game_room.game_table.characters.pc.complete.map do |character|
      { streams: "game_tables/character_vitals/streams", locals: { character: } }
    end
  end

  def initialize(character)
    @character = character
  end

  def to_the_table
    game_table = @character.game_table
    game_table.in_its_language do
      streams = ApplicationController.render(partial: "game_tables/character_vitals/streams", formats: [:turbo_stream],
                                             locals: { character: @character })
      Turbo::StreamsChannel.broadcast_stream_to(game_table, content: streams)
    end
    TurnByTurns::TurnCardSender.to_player_of(@character)
  end
end
