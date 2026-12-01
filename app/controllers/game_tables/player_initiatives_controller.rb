module GameTables
  class PlayerInitiativesController < ApplicationController
    before_action :set_participation

    def create
      @player_initiative = TurnByTurns::PlayerInitiative.new(@participation, typed_die:)
      @player_initiative.call
      TurnByTurns::GameMasterStripSender.new(@participation.game_table).call(rolled: "players")
      show_prompt(awaited: false)
    rescue TurnByTurns::PlayerInitiative::NotAwaited
      head :not_found
    rescue TurnByTurns::PlayerInitiative::InvalidDie
      show_prompt(awaited: true, status: :unprocessable_content,
                  error: t(".invalid_die", sides: @player_initiative.sides), typed_die:)
    end

    private

    def set_participation
      @participation = current_user.participations.accepted.player.find_by!(game_table_id: params[:game_table_id])
    end

    def typed_die
      params[:player_initiative]&.fetch(:typed_die, "")
    end

    def show_prompt(awaited:, status: :ok, **form)
      locals = { game_table: @participation.game_table, awaited:, **form }
      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: turbo_stream.replace(GameRoomInitiativeHelper::INITIATIVE_PROMPT_ID,
                                                    partial: "game_rooms/initiative_prompt", locals:), status:
        end
        format.html { redirect_to game_table_path(@participation.game_table) }
      end
    end
  end
end
