# « Fin de tour » of a player (decisions of 3 December): on the turn of their character or of one of its companions,
# the turn goes to the next fighter, as « Tour suivant » of the game master. from: the token whose turn their page
# showed; the turn already moved on (a second click, the game master quicker), nothing changes. Only a person accepted
# at the table, and a token they move (BoardToken#movable_by?); any other is a 404. Never while a hit of the token
# waits for its damage (TurnAttacks::WeaponDamage): the player rolls them first; nor while the game master decides
# on an attack of opportunity against it (WaitsForAReaction)
module GameTables
  class TurnEndsController < ApplicationController
    include ShowsCombatStrip
    include PassesTheTurn
    include AnswersInTheRoom

    def create
      @participation = current_user.participations.accepted.find_by!(game_table_id: params[:game_table_id])
      @game_table = @participation.game_table
      token = token_of_the_table(params.require(:from))
      raise ActiveRecord::RecordNotFound unless token.movable_by?(@participation)
      return answer_in_the_room(alert: t(".damage_to_roll")) if TurnAttacks::WeaponDamage.waiting_for?(token)
      return answer_in_the_room(alert: t("game_rooms.reaction_pause.waiting")) if ReactionOffers.awaited_against?(token)

      pass_the_turn(from: token.id)
      show_combat_strip
    rescue TurnByTurns::NextTurn::NotRunning
      show_combat_strip
    end

    private

    def token_of_the_table(token_id)
      BoardToken.joins(:game_map).where(game_maps: { game_table_id: @game_table.id }).find(token_id)
    end
  end
end
