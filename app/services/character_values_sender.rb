# The values of a player's character drawn again for the whole table (game_tables/character_vitals/_streams), from
# outside a request of its player: a rule of the table changed (TableBroadcasts#show_the_rules_in_play)
class CharacterValuesSender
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
  end
end
