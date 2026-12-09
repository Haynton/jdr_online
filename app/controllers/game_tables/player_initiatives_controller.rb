module GameTables
  class PlayerInitiativesController < ApplicationController
    before_action :set_participation
    rescue_from TurnByTurns::PlayerInitiative::TypedDieRefused, with: :show_the_prompt_without_typed_die

    def create
      @player_initiative = TurnByTurns::PlayerInitiative.new(@participation, typed_die:)
      @player_initiative.call
      tell_the_table
      show_prompt(awaited: false, rolled: @player_initiative.result)
    rescue TurnByTurns::PlayerInitiative::NotAwaited
      # Rolled meanwhile (another tab or device of the player), or no longer awaited: the window closes
      show_prompt(awaited: false)
    rescue TurnByTurns::PlayerInitiative::InvalidDie
      show_prompt(awaited: true, status: :unprocessable_content,
                  error: t(".invalid_die", sides: @player_initiative.sides), typed_die:)
    end

    private

    # Turned off by the game master since the window opened: it comes back without the field
    def show_the_prompt_without_typed_die
      show_prompt(awaited: true, status: :unprocessable_content)
    end

    # The strips of everyone, and the die rolled shown on every tab and device of the player, not only this one
    def tell_the_table
      game_table = @participation.game_table
      strips = TurnByTurns::StripSender.new(game_table)
      strips.to_game_master(rolled: CombatStrip.place_key(@participation.character, nil))
      strips.to_players
      TurnByTurns::InitiativePromptsSender.new(game_table).to(@participation, rolled: @player_initiative.result)
    end

    def set_participation
      @participation = current_user.participations.accepted.player.find_by!(game_table_id: params[:game_table_id])
    end

    def typed_die
      params.permit(player_initiative: [:typed_die]).dig(:player_initiative, :typed_die)
    end

    # The initiative of the panel « Dés » goes once rolled, like the window
    def dice_initiative_stream
      turbo_stream.replace(GameRoomDiceHelper::INITIATIVE_ID, partial: "game_rooms/panels/dice_initiative",
                                                              locals: { game_room: GameRoom.new(@participation) })
    end

    def show_prompt(awaited:, status: :ok, **form)
      locals = { game_table: @participation.game_table, participation: @participation, awaited:, **form }
      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: [turbo_stream.replace(GameRoomInitiativeHelper::INITIATIVE_PROMPT_ID,
                                                     partial: "game_rooms/initiative_prompt", locals:),
                                dice_initiative_stream], status:
        end
        format.html { redirect_to game_table_path(@participation.game_table) }
      end
    end
  end
end
