module ReactionOffers
  # The window of a player whose character a creature hit (game_rooms/_reaction_prompt), sent on their own stream when
  # it is offered and when it is answered (then empty), and « En attente de la réaction de Mirelle » under the attacks
  # of the creature (game_rooms/_reaction_wait), sent to the game master; in the language of the table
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

    # line: a hit of the creature, nil for a line written before it kept its creature, or one removed since
    def to_game_master(line)
      token = BoardToken.find_by(id: line.event_params["creature_token_id"])
      return unless token

      @game_table.in_its_language do
        Turbo::StreamsChannel.broadcast_replace_to(@game_table, GameTableChannel::GAME_MASTER_AUDIENCE,
                                                   target: ReactionPromptsHelper.wait_id(token),
                                                   attributes: { method: :morph },
                                                   partial: "game_rooms/reaction_wait", locals: { token: })
      end
    end
  end
end
