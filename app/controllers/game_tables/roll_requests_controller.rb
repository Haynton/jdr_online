# The rolls the game master asks from the game room (RollRequest): asked to the table, to some players or to creatures
# of the board (create, RollRequests::Sender), rolled for the players who still wait (update, « Lancer pour eux »),
# closed (destroy). Only
# the game master of the table; anyone else gets a 404. What changes is sent live (RollRequests::Screens): the answer
# says nothing more. A request the window does not offer is refused
module GameTables
  class RollRequestsController < ApplicationController
    before_action :set_game_master
    before_action :set_roll_request, only: %i[update destroy]

    def create
      request = RollRequests::Sender.new(@game_master, request_params).call
      @rolled_answers = request.answers.reload.select(&:rolled?)
      spend_the_action_of_the_creature(request)
      respond_to do |format|
        format.turbo_stream
        format.html { redirect_to game_table_path(@game_master.game_table) }
      end
    rescue RollRequests::Sender::InvalidRequest
      head :unprocessable_content
    end

    def update
      @roll_request.answers.awaited.includes(participation: :character).find_each do |answer|
        RollRequests::AnswerRoller.new(@game_master, answer).call
      rescue DiceRolls::Roller::InvalidRoll
        next
      end
      answer_the_room
    end

    def destroy
      RollRequests::Closer.new(@game_master, @roll_request).call
      answer_the_room
    end

    private

    def set_game_master
      @game_master = current_user.participations.accepted.game_master.find_by!(game_table_id: params[:game_table_id])
    end

    def set_roll_request
      @roll_request = @game_master.game_table.roll_requests.find(params[:id])
    end

    def request_params
      asked = params.require(:roll_request).permit(:field_key, :sides, :count, :bonus, :mode_key, :difficulty,
                                                   :result_seen_by, :damage, :half_on_success, :origin_token_id,
                                                   participation_ids: [], character_ids: [], own: {})
      asked.to_h.symbolize_keys
    end

    # Its breath spends the action of the creature whose turn it is, on both sides
    def spend_the_action_of_the_creature(request)
      token_id = params.dig(:roll_request, :spends_action_of).presence
      return unless token_id && request.damage.present?

      @acting_token = RollRequests::CreatureActionSpent.new(@game_master.game_table, token_id).call
      TurnByTurns::TurnActionsSender.new(@game_master.game_table).after_an_action_spent(@acting_token) if @acting_token
    end

    # Without JavaScript, back to the room
    def answer_the_room
      respond_to do |format|
        format.turbo_stream { render turbo_stream: [] }
        format.html { redirect_to game_table_path(@game_master.game_table) }
      end
    end
  end
end
