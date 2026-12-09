module TurnAttacks
  # An attack of opportunity answers the line of a creature that left the reach of the attacker
  # (ReactionOffers::ReachLeft): the creature the line names, measured from the last cell it stood on within reach.
  # The line is answered at once, under its lock: two clicks never strike twice
  class FromWhereItLeft
    def initialize(line, attacker, weapon_line)
      @params = line.event_params
      @line = line
      @attacker = attacker
      @weapon_line = weapon_line
      @cell_length = attacker.character.game_table.grid["cell_length"].to_d
    end

    def call(target)
      raise WeaponAttack::Refused unless named?(target) && ReactionOffers.close(@line, ReactionOffers::CAST)

      cell = ReactionOffers::ReachLeft::Cell.new(column: @params["left_column"], row: @params["left_row"])
      distance = GridDistance.between(@attacker, cell, @cell_length)
      Targets::Target.new(token: target.token, distance:,
                          status: Reach.new(@weapon_line, @cell_length).status(distance))
    end

    private

    def named?(target)
      @params.values_at("target_token_id", "creature_token_id") == [@attacker.id, target.token.id]
    end
  end
end
