# The conditions of a fighter in the game room (FighterConditions), always kept by its character: a player's are sent
# by GameTables::CharacterConditionsController; an NPC's or an enemy's by its token on its card
# (GameTables::BoardTokens::ConditionsController, TokenHitPoints#conditions_holder) or by itself in the tab « En jeu »
# of its window, placed on the board or not (GameTables::NpcConditionsController)
module FighterConditionsHelper
  # The list of the conditions of a fighter, its chips removing each (game_rooms/_fighter_conditions)
  def fighter_conditions_list(fighter_owner)
    render "game_rooms/fighter_conditions", owner_key: fighter_conditions_owner_key(fighter_owner),
                                            entries: fighter_conditions_holder(fighter_owner).condition_entries,
                                            path_of: ->(key) { fighter_condition_path(fighter_owner, key) }
  end

  # Where « Ajouter un état » sends the condition picked
  def fighter_conditions_path(fighter_owner)
    if token?(fighter_owner)
      return game_table_board_token_conditions_path(fighter_owner.character.game_table, fighter_owner)
    end
    return game_table_npc_conditions_path(fighter_owner.game_table, fighter_owner) unless fighter_owner.pc?

    game_table_character_vital_conditions_path(fighter_owner.game_table, fighter_owner)
  end

  private

  def fighter_condition_path(fighter_owner, key)
    if token?(fighter_owner)
      return game_table_board_token_condition_path(fighter_owner.character.game_table, fighter_owner, key)
    end
    return game_table_npc_condition_path(fighter_owner.game_table, fighter_owner, key) unless fighter_owner.pc?

    game_table_character_vital_condition_path(fighter_owner.game_table, fighter_owner, key)
  end

  # « token-34 » on its card, « npc-12 » in the window of a creature, « character-12 » for a player
  def fighter_conditions_owner_key(fighter_owner)
    return "token-#{fighter_owner.id}" if token?(fighter_owner)

    fighter_owner.pc? ? "character-#{fighter_owner.id}" : "npc-#{fighter_owner.id}"
  end

  def fighter_conditions_holder(fighter_owner)
    token?(fighter_owner) ? fighter_owner.conditions_holder : fighter_owner
  end

  def token?(fighter_owner)
    fighter_owner.is_a?(BoardToken)
  end
end
