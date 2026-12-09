# The table of the tests of a reaction offered out of the turn (ReactionOffers), on top of TurnAttackBoard: Grom
# knows « Bouclier », cast with the reaction out of his turn, and the goblin swings a cimeterre
module ReactionBoard
  TURN_ACTIONS = [{ "key" => "action", "label" => "Action" }, { "key" => "reaction", "label" => "Réaction" }].freeze
  SPELL_CASTING = { "casting_time_from" => "casting_time",
                    "casting_times" => [{ "casting_time" => "Action", "turn_action" => "action" },
                                        { "casting_time" => "Réaction", "turn_action" => "reaction",
                                          "out_of_turn" => true }],
                    "range_from" => "range_distance",
                    "reaction_triggers" => { "trigger_from" => "reaction_trigger",
                                             "triggers" => [{ "option" => "Touché", "trigger" => "hit" },
                                                            { "option" => "Dégâts subis", "trigger" => "damage" },
                                                            { "option" => "Sort lancé", "trigger" => "spell_cast" },
                                                            { "option" => "Chute", "trigger" => "fall" }] } }
                  .freeze
  DEFENSE = { "key" => "armor_class", "label" => "Classe d'armure", "abbreviation" => "CA", "type" => "number",
              "game_room" => ["defense"] }.freeze
  ATTACKS = [{ "name" => "Cimeterre", "to_hit" => 4, "damage" => "1d6+2 tranchants" }].freeze
  # Always prepared: they count in no group of the class (CharacterSpellsValidator)
  # Each reaction answers its own trigger (ReactionTriggers): Représailles infernales a damage taken, never a hit;
  # Contresort a spell cast within 18 m, Feuille morte a fall
  SPELLS = [["shield", "Bouclier", "Réaction, quand vous êtes touché", "Touché", nil],
            ["hellish-rebuke", "Représailles infernales", "Réaction, quand vous subissez des dégâts", "Dégâts subis", 18],
            ["counterspell", "Contresort", "Réaction, quand une créature lance un sort", "Sort lancé", 18],
            ["feather-fall", "Feuille morte", "Réaction, quand une créature tombe", "Chute", 18],
            ["magic-missile", "Projectile magique", "Action", nil, 36]].map do |key, name, casting_time, trigger, range|
    { "key" => key, "name" => name, "level" => 1, "always_prepared" => true,
      "properties" => { "level" => 1, "casting_time" => casting_time, "reaction_trigger" => trigger,
                        "range_distance" => range }.compact }
  end.freeze

  # Grom, a mage of level 3 (4 slots of level 1, 2 of level 2) with an armour class of 12, knows « Bouclier »; the
  # goblin swings a cimeterre
  def declare_the_reaction
    @game_table.update!(template_snapshot: { "character_fields" => character_fields,
                                             "npc_fields" => { "fields" => npc_fields } })
    sheet = @grom_token.character.sheet.merge("class" => "Mage", "level" => 3, "armor_class" => 12)
    @grom_token.character.update!(sheet:, spells: SPELLS)
    @goblin.character.update!(sheet: @goblin.character.sheet.merge("attacks" => ATTACKS))
  end

  def declare_the_attack_of_opportunity(turn_action = "reaction")
    snapshot = @game_table.template_snapshot
    rules = snapshot.dig("character_fields", "weapon_attacks").merge("opportunity_turn_action" => turn_action).compact
    snapshot["character_fields"]["weapon_attacks"] = rules
    @game_table.update!(template_snapshot: snapshot)
  end

  # « Autre réaction »: the reaction a player describes in their own words (GeneralActions::React)
  def declare_the_described_reaction
    snapshot = @game_table.template_snapshot
    snapshot["character_fields"]["improvised_reaction"] = { "turn_action" => "reaction" }
    @game_table.update!(template_snapshot: snapshot)
  end

  def character_fields
    spellcaster = EquipmentSpellsTemplateBuilder.fields.select { |field| %w[class level].include?(field["key"]) }
    board_fields = TurnAttackBoard::CHARACTER_FIELDS
    board_fields.merge(EquipmentSpellsTemplateBuilder.character_fields).except("creation_steps").merge(
      "fields" => board_fields["fields"] + spellcaster + [DEFENSE], "turn_actions" => TURN_ACTIONS,
      "spell_casting" => SPELL_CASTING
    )
  end

  def npc_fields
    TurnAttackBoard::NPC_FIELDS["fields"] + [{ "key" => "attacks", "label" => "Attaques", "type" => "attacks" }]
  end

  # The d20 gives the face asked, the cimeterre adds 4; offered as the controller does
  def goblin_rolls(face)
    target = TurnAttacks::CreatureTargets.new(@goblin).find(@grom_token.id)
    dice = TurnAttackBoard::FixedDice.new(face)
    line = DiceRolls::CreatureAttackRecorder.new(@goblin, ATTACKS.first, "hit", target:, random: dice).call
    ReactionOffers::Offer.new(line).call
    line.reload
  end

  # Grom takes the damage on 20 hit points
  def give_grom_hit_points
    snapshot = @game_table.template_snapshot
    snapshot["character_fields"]["fields"] += [TurnAttackBoard::NPC_FIELDS["fields"].last]
    @game_table.update!(template_snapshot: snapshot)
    character = @grom_token.character
    character.update!(sheet: character.sheet.merge("hp" => { "current" => 20, "max" => 20 }))
  end

  # Its damage on Grom, each die on the face asked
  def goblin_wounds(face)
    target = TurnAttacks::CreatureTargets.new(@goblin).find(@grom_token.id)
    dice = TurnAttackBoard::FixedDice.new(face)
    line = DiceRolls::CreatureAttackRecorder.new(@goblin, ATTACKS.first, "damage", target:, random: dice).call
    ReactionOffers::Offer.new(line).call
    line.reload
  end
end
