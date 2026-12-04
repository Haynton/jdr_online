# A player rolls what the game master asked of them (RollRequests::AnswerRoller), by the server or from their own dice
# typed by hand where the table allows it. Only their own answer to a request still open: anyone else gets a 404. The
# window and the follow-up of the game master change live (RollRequests::Screens)
module GameTables
  class RollRequestAnswersController < ApplicationController
    def update
      player = current_user.participations.accepted.player.find_by!(game_table_id: params[:game_table_id])
      answer = player.roll_request_answers.find(params[:id])
      RollRequests::AnswerRoller.new(player, answer, faces: typed_faces).call
      respond_to do |format|
        format.turbo_stream { render turbo_stream: [] }
        format.html { redirect_to game_table_path(player.game_table) }
      end
    rescue DiceRolls::Roller::InvalidRoll
      head :unprocessable_content
    end

    private

    def typed_faces
      faces = params.dig(:roll_request_answer, :faces)
      Array(faces).map(&:to_i) if faces.present?
    end
  end
end
