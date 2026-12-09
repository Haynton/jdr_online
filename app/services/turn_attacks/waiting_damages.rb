module TurnAttacks
  # « Tour suivant » with a hit whose damage its player has not rolled (decision of Anthony, 9 December, after the
  # review of Julien): the server rolls it, as « Lancer les dégâts » would; never lost, never dealt on another's turn
  class WaitingDamages
    def initialize(game_table)
      @game_table = game_table
    end

    def call
      WeaponDamage.lines_waiting_in(@game_table).filter_map do |line|
        attacker = BoardToken.find_by(id: line.event_params["attacker_token_id"])
        WeaponDamage.new(attacker, line.id).call if attacker
      rescue WeaponDamage::Refused
        nil
      end
    end
  end
end
