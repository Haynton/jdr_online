module TurnAttacks
  # How far an attack of an NPC or an enemy strikes (decision of Anthony, 5 December: the window « Attaquer » greys a
  # target out of reach), from its reach and its range in numbers (FieldTypes::Attacks), by the rule of the weapons of
  # the players (Reach): a reach alone strikes in melee, a range alone shoots, both are a weapon thrown (« Allonge
  # 1,50 m ou portée 6/18 m »). An attack without them (an NPC typed before, a reach only in words) is never out of
  # reach: the game master judges it
  class CreatureReach
    def initialize(attack, cell_length)
      @attack = attack
      @cell_length = cell_length
    end

    def status(distance)
      return :normal unless measured?

      Reach.new(weapon_line, @cell_length).status(distance)
    end

    private

    def measured?
      @attack.values_at("reach", "range_normal").any?(Numeric)
    end

    def weapon_line
      { "ranged" => !@attack["reach"].is_a?(Numeric), "reach" => @attack["reach"],
        "range_normal" => @attack["range_normal"], "range_long" => @attack["range_long"] }
    end
  end
end
