# « Lancer les dégâts » in the window of dice of a player's weapon attack, after a hit (TurnAttacks::WeaponDamage,
# decision of Anthony, 8 December): only the player of the token. Its damage taken at once (to the game master's
# page), the line of the attack drawn again with it in the feed of the table, the dice of the damage in the window, to
# the player and to the game master. Refused (rolled already, undone by the game master): the window goes away, a 422
module GameTables
  module BoardTokens
    class WeaponDamagesController < ApplicationController
      include TokenOfPlayer
      include ShowsAttackDice

      def create
        result = TurnAttacks::WeaponDamage.new(@token, params.require(:chat_message_id)).call
        result.chat_message.send_again_to_table
        send_the_attack_to_the_game_master(result, damage_step: true)
        render turbo_stream: attack_dice_stream(result, game_master: false, damage_step: true)
      rescue TurnAttacks::WeaponDamage::Refused, ActionController::ParameterMissing
        render turbo_stream: turbo_stream.update(CreatureAttacksHelper::ROLL_WINDOW_ID, ""),
               status: :unprocessable_content
      end
    end
  end
end
