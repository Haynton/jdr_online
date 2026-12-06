module CharacterSheets
  # The unarmed strike of a player's character (Anthony's bug 11 of 6 December, SRD 5.2.1), declared by the template
  # (weapon_attacks.unarmed_strike: its name, its damage before the melee modifier, its type of damage): the melee
  # ability and the proficiency bonus to hit, 1 + the modifier of damage (never under 0), bludgeoning. The Martial Arts
  # of the monk roll their die instead, with the better of the melee ability and theirs, and give a second strike that
  # spends a bonus action (MartialArts#bonus_strike_action, its name followed by the name of that action: « Frappe à
  # mains nues, action bonus »). In the form of the lines of WeaponAttacks
  class UnarmedStrikes
    # settings: those of the weapon attacks of the template; computed: the values of its sheet
    def initialize(character, settings, martial_arts, computed)
      @character = character
      @settings = settings
      @strike = settings["unarmed_strike"]
      @martial_arts = martial_arts
      @computed = computed
    end

    # damage_type_name: the name the field of the items gives its type of damage
    def call(damage_type_name:)
      ability, modifier = ability_and_modifier
      line = { "name" => @strike["name"], "to_hit" => modifier + proficiency, "damage_type" => @strike["damage_type"],
               "damage_kind" => damage_type_name, "ability" => ability }
      line.merge!(damage_of(modifier + @character.stance_damage_bonus(ability), damage_type_name))
      bonus_action = @martial_arts.bonus_strike_action
      return [line.compact] unless bonus_action

      bonus_line = line.merge("name" => "#{line['name']}, #{action_label(bonus_action)}", "turn_action" => bonus_action)
      [line.compact, bonus_line.compact]
    end

    private

    # The melee one, or the better of it and that of the Martial Arts (the melee one when even)
    def ability_and_modifier
      keys = [@settings["melee_ability"], (@martial_arts.ability if @martial_arts.active?)].compact
      keys.map { |key| [key, @computed[:modifiers][key].to_i] }
          .max_by.with_index { |(_, value), index| [value, -index] }
    end

    def proficiency
      @computed[:values][@settings["proficiency"]].to_i
    end

    def damage_of(bonus, type_name)
      if @martial_arts.active?
        return { "damage" => ["#{@martial_arts.die}#{signed(bonus)}", type_name].compact_blank.join(" ") }
      end

      total = [@strike["damage"].to_i + bonus, 0].max
      { "damage" => [total, type_name].compact_blank.join(" "), "damage_flat" => total }
    end

    def action_label(key)
      @character.game_table.turn_actions.find { |action| action["key"] == key }&.dig("label")&.downcase_first || key
    end

    def signed(number)
      return "" if number.zero?

      number.negative? ? number.to_s : "+#{number}"
    end
  end
end
