# The conditions of a fighter in the game room (FighterConditions): those of a player's character are on the character
# (GameTables::CharacterConditionsController), those of an NPC or an enemy on its token, or on its character when it is
# one of a kind (TokenHitPoints#conditions_holder, GameTables::BoardTokens::ConditionsController)
module FighterConditionsHelper
  # The list of the conditions of a fighter, its chips removing each (game_rooms/_fighter_conditions)
  def fighter_conditions_list(fighter_owner)
    render "game_rooms/fighter_conditions", owner_key: fighter_conditions_owner_key(fighter_owner),
                                            entries: fighter_conditions_holder(fighter_owner).condition_entries,
                                            path_of: ->(key) { fighter_condition_path(fighter_owner, key) }
  end

  # Where « Ajouter un état » sends the condition picked
  def fighter_conditions_path(fighter_owner)
    if fighter_owner.is_a?(Character)
      return game_table_character_vital_conditions_path(fighter_owner.game_table, fighter_owner)
    end

    game_table_board_token_conditions_path(fighter_owner.character.game_table, fighter_owner)
  end

  private

  def fighter_condition_path(fighter_owner, key)
    if fighter_owner.is_a?(Character)
      return game_table_character_vital_condition_path(fighter_owner.game_table, fighter_owner, key)
    end

    game_table_board_token_condition_path(fighter_owner.character.game_table, fighter_owner, key)
  end

  def fighter_conditions_owner_key(fighter_owner)
    fighter_owner.is_a?(Character) ? "character-#{fighter_owner.id}" : "token-#{fighter_owner.id}"
  end

  def fighter_conditions_holder(fighter_owner)
    fighter_owner.is_a?(Character) ? fighter_owner : fighter_owner.conditions_holder
  end
end
