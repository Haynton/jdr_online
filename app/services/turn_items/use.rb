module TurnItems
  # « Utiliser » an item of the bag on a turn (a potion, a rope, a scroll): every item but the weapons, armours and
  # shields, which « Attaquer » and the equipment are for. Spends the action of the turn its category says, takes one
  # away when its category is used up (a potion drunk), and writes « Grom utilise Potion de soins » in the feed. An item
  # that heals (ItemUses#healing_of) gives its dice, rolled by the server, to the hit points of who uses it; the game
  # master applies the rest. The last one used up is gone from the bag: its line keeps a copy, for
  # the game master to put it back by undoing the line (decision of Anthony, 4 December)
  class Use < Base
    COPIED_ATTRIBUTES = %w[key name description properties attuned curse_revealed curse_lifted sentience].freeze

    private

    def allowed?(item) = !item.equippable?

    def turn_action_of(item) = @item_uses.turn_action_of(item)

    def act_on(item)
      healing = { healed: [heal_with(item)].compact.presence }.compact
      return record("item_used", item, **healing) unless @item_uses.consumed?(item)

      last_one = item.attributes.slice(*COPIED_ATTRIBUTES) if item.quantity <= 1
      record("item_used", item, consumed: true, item_copy: last_one, **healing)
      item.take_one_away
    end

    # The hit points it really gave back (never past the maximum), kept on the line like those of a spell
    # (TurnSpells::Healing), to show them and take them back
    def heal_with(item)
      dice = @item_uses.healing_of(item)
      return unless dice && @token.hit_points

      @token.character.lock!
      result = DiceRolls::Roller.new(count: dice.count, sides: dice.sides, bonus: dice.bonus, random: @random).call
      before = @token.hit_points["current"]
      death_saves = @token.character.death_saves_cleared_by_healing
      @token.change_hit_points(result.total)
      @token.save_hit_points
      { "character_id" => @token.character.id, "target" => @token.displayed_name, "notation" => result.notation,
        "hit_points_healed" => @token.hit_points["current"] - before, "death_saves" => death_saves }.compact
    end
  end
end
