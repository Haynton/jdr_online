class CombatStrip
  # What every strip of the same moment reads alike: the tokens of the board and each fighter's values. Shared by the
  # strips a sender draws, one per person (TurnByTurns::StripSender): read once, not once per person
  class Roster
    def initialize(game_table)
      @game_table = game_table
      @fighters = {}
      @tokens_seen = {}
    end

    def party
      @party ||= @game_table.characters.pc.includes(participation: :user, avatar_attachment: :blob).order(:name).to_a
    end

    # Those hidden from the players for the game master only; nothing for the players while the board is not shown
    def tokens_seen_by(game_master:)
      @tokens_seen[game_master] ||= if game_master then board_tokens
                                    elsif @game_table.board_map_shown? then board_tokens.reject(&:hidden?)
                                    else []
                                    end
    end

    def fighter_of(character, side, token: nil)
      @fighters[[character.id, side, token&.id]] ||= build_fighter(character, side, token)
    end

    private

    def board_tokens
      @board_tokens ||= tokens_of_the_board
    end

    def tokens_of_the_board
      board_map = @game_table.board_map_seen_by(game_master: true)
      return [] unless board_map

      board_map.board_tokens.includes(character: { avatar_attachment: :blob }).to_a
    end

    def build_fighter(character, side, token)
      fields = side == :player ? @game_table.character_sheet_fields : @game_table.npc_sheet_fields
      Fighter.new(character:, token:, side:, gauge: gauge_of(character, fields),
                  armor_class: character.armor_class_shown,
                  attacks: attacks_of(character, fields),
                  spell_slots: (side == :player ? character.spell_slot_pools : []))
    end

    # A creature's are in its sheet (CharacterVitals; TokenHitPoints for its token), a player's too
    def gauge_of(character, fields)
      return creature_gauge(character) unless character.pc?

      field = fields.find { |candidate| candidate["receives_damage"] }
      value = character.sheet.to_h[field["key"]] if field
      return unless value.is_a?(Hash) && value["max"].to_i.positive?

      { current: value["current"].to_i, max: value["max"].to_i }
    end

    def creature_gauge(character)
      points = character.hit_points
      { current: points["current"].to_i, max: points["max"].to_i } if points && points["max"].to_i.positive?
    end

    # A player's character attacks with the weapons it holds (CharacterSheets::WeaponAttacks); a creature with the
    # attacks of its sheet
    def attacks_of(character, fields)
      return CharacterSheets::WeaponAttacks.new(character).call if character.pc?

      field = fields.find { |candidate| candidate["type"] == "attacks" }
      Array(character.sheet.to_h[field["key"]]) if field
    end
  end
end
