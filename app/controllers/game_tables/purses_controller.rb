# A player takes coins out of the money of their character (a purchase, a bribe), from the panel « Inventaire » of the
# game room: a coin its template declares (currency: true, CharacterMoney), an amount of 1 or more, never below 0. Never
# added: money comes from the game master (« Donner de l'argent », GameTables::MoneyGiftsController; decision of
# Anthony, 6 December: « le joueur ne doit pas pouvoir s'ajouter de l'or »; adding was allowed since 26 November).
# Saved: only a player accepted at the table, for their own complete character; anyone else gets a 404. The answer
# redraws the panel in place, the error under the form when the amount is refused; the purse goes to the table too
# (the window of the game master, SharesCharacterChanges)
module GameTables
  class PursesController < ApplicationController
    include SharesCharacterChanges

    def update
      participation = current_user.participations.accepted.player.find_by!(game_table_id: params[:game_table_id])
      character = participation.character
      field = character&.complete? && character.currency_field(params[:coin])
      raise ActiveRecord::RecordNotFound unless field

      error = Character.transaction { change_money(character, field) }
      locals = { game_room: GameRoom.new(participation), purse_error: error, purse_coin: field["key"] }
      render turbo_stream: turbo_stream.replace("game-room-inventory", partial: "game_rooms/panels/inventory",
                                                                       locals: locals),
             status: error ? :unprocessable_content : :ok
    end

    private

    # The error to show, nil once the coins are taken out
    def change_money(character, field)
      amount = Integer(params[:amount].to_s, exception: false)
      return t(".invalid_amount") unless amount&.positive?

      character.lock!
      error = character.change_money(field, -amount)
      return money_error(error, character, field) if error

      return t(".not_saved") unless character.save

      share_the_new_values(character)
      nil
    end

    def money_error(error, character, field)
      t(".#{error}", count: character.coins_of(field), max: field["max"] || CharacterMoney::MONEY_LIMIT,
                     coin: field["abbreviation"] || field["label"])
    end
  end
end
