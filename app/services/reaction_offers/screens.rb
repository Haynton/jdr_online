module ReactionOffers
  # The window of a player whose character a creature hit (game_rooms/_reaction_prompt), sent on their own stream when
  # it is offered and when it is answered (then empty), in the language of the table
  class Screens
    def initialize(game_table)
      @game_table = game_table
    end

    def to_player(player)
      line = ReactionOffers.awaited_line_for(player)
      @game_table.in_its_language do
        Turbo::StreamsChannel.broadcast_replace_to(@game_table, player, target: ReactionPromptsHelper::PROMPT_ID,
                                                                        partial: "game_rooms/reaction_prompt",
                                                                        locals: { line: })
      end
    end
  end
end
