# A stance of a player's character taken or ended from its card (decision of Anthony, 5 December: « interrupteur en
# rage sur la card du barbare », CharacterStances): its player for their own, the game master for any player, a 404
# for anyone else (SharesCharacterVitals). Taken, it spends a use of its resource and, in a fight, the action of the
# turn it declares: on its own turn for a player, the game master whenever they like (the action spent when it is its
# turn). Refused with a 422 without a use left, already in a stance, or the action of its turn gone: the stance
# sent back as it stands, greyed with its reason. Written in the
# feed, and sent to the whole table at once (game_tables/character_vitals/_streams)
module GameTables
  class CharacterStancesController < ApplicationController
    include SharesCharacterVitals

    before_action { find_character_of_table(params[:character_vital_id]) }

    def create
      declared = @character.stances.find { |stance| stance["key"] == params[:key] } or raise ActiveRecord::RecordNotFound
      return refuse if @character.take_stance(declared) || !spend_the_turn_action(declared)

      save_and_share do
        ChatMessage.record_event(@game_table, "stance_taken", fighter: @character.name, stance: declared["label"])
        send_the_turn_actions
      end
    end

    def destroy
      ended = @character.end_stance or return head(:unprocessable_content)

      save_and_share do
        ChatMessage.record_event(@game_table, "stance_ended", fighter: @character.name, stance: ended["label"])
      end
    end

    private

    # In a fight, the action the stance declares: the player only on the turn of their character
    def spend_the_turn_action(declared)
      return true unless declared["turn_action"] && @game_table.turn_by_turn&.running?

      @turn_token = @character.turn_token_now
      return @participation.game_master? unless @turn_token

      @turn_token.spend_turn_action_as_a_player(declared["turn_action"])
    end

    # The stance as it stands, greyed with its reason, in place of a button the page had kept: the action of the turn
    # spent from its case meanwhile, or the use spent from another page
    def refuse
      render turbo_stream: turbo_stream.replace("character-#{@character.id}-stance",
                                                partial: "game_rooms/vitals/stance",
                                                locals: { character: @character.reload }),
             status: :unprocessable_content
    end

    def send_the_turn_actions
      return unless @turn_token

      TurnByTurns::TurnActionsSender.new(@game_table).after_click(@turn_token,
                                                                  by_game_master: @participation.game_master?)
    end
  end
end
