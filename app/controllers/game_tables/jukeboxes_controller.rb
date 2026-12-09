module GameTables
  class JukeboxesController < ApplicationController
    include TableOfGameMaster
    include AnswersInTheRoom

    def update
      JukeboxPlayer.new(@game_table).call(params.require(:command), track_key: params[:track_key], loop: loop_param)
      answer_in_the_room
    rescue JukeboxPlayer::UnknownCommand, JukeboxPlayer::UnknownTrack
      head :unprocessable_content
    end

    private

    def loop_param
      ActiveModel::Type::Boolean.new.cast(params.fetch(:loop, "true"))
    end
  end
end
