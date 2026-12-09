module TurnAttacks
  # « Lancer les dégâts » of a player after a hit (decision of Anthony, 8 December: the player rolls their own dice,
  # « comme dans un vrai JDR »): the dice kept on the line of the attack (WeaponAttack#damage_to_roll), twice on a
  # critical hit, taken from the target, written on the same line; the game master undoes both at once from the feed.
  # Once only, by the attacker, never on a line undone. Under the lock of the line, then of the target
  class WeaponDamage
    class Refused < StandardError; end

    Result = Data.define(:chat_message, :target)
    OUTCOMES = WeaponAttack::EVENT_KEYS.invert.slice("weapon_attack_hit", "weapon_attack_critical").freeze

    # The last hit of this character still waiting for its damage: its window opens again with the room
    def self.waiting_line(character)
      waiting_lines(character.game_table, BoardToken.where(character:).select(:id)).order(:id).last
    end

    # A fighter whose hit waits for its damage: its turn does not end before (TurnEndsController)
    def self.waiting_for?(token)
      waiting_lines(token.character.game_table, [token.id]).exists?
    end

    # Every hit of the table still waiting for its damage: rolled by the server when the turn moves on
    def self.lines_waiting_in(game_table)
      waiting_lines(game_table, BoardToken.where(game_map_id: game_table.game_maps.select(:id)).select(:id))
    end

    def self.waiting_lines(game_table, token_ids)
      game_table.chat_messages.where(event_key: OUTCOMES.keys, undone_at: nil)
                .where("event_params @> ?", { damage_pending: true }.to_json)
                .where("(event_params ->> 'attacker_token_id')::bigint IN (?)", token_ids)
    end
    private_class_method :waiting_lines

    def initialize(attacker, chat_message_id, random: Random.new)
      @attacker = attacker
      @chat_message_id = chat_message_id
      @random = random
    end

    def call
      ActiveRecord::Base.transaction do
        line = pending_line or raise Refused
        target = locked_target(line.event_params["target_token_id"])
        line.update!(event_params: line.event_params.except("damage_pending").merge(dealt(line, target)))
        Result.new(chat_message: line, target:)
      end
    end

    private

    def pending_line
      line = @attacker.character.game_table.chat_messages.lock.find_by(id: @chat_message_id)
      return unless line && OUTCOMES.key?(line.event_key) && !line.undone?

      params = line.event_params
      line if params["damage_pending"] && params["attacker_token_id"] == @attacker.id
    end

    # A target taken off the board since the hit takes nothing: the dice still roll, the window never stays stuck
    def locked_target(token_id)
      target = BoardToken.find_by(id: token_id)
      [target, target.character].each(&:lock!) if target
      target
    end

    def dealt(line, target)
      params = line.event_params
      weapon = { "damage" => params["damage_notation"], "damage_die_minimum" => params["damage_die_minimum"] }
      damage = TurnAttacks.roll_weapon_damage(weapon, OUTCOMES.fetch(line.event_key), random: @random)
      dealt = if target
                TurnAttacks.deal_damage(target, damage, params["damage_type"])
              else
                TurnAttacks.damage_params(damage, DamageDefenses.new([], {}).apply(damage.total, nil))
              end
      dealt.deep_stringify_keys
    end
  end
end
