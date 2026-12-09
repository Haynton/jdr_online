# The line of the states of the turn card of a player (game_rooms/player_turn_card/_states): what they keep up first,
# in gold, ended from its cross (the concentration, the stance), then the conditions the game master tells
module PlayerTurnCardStatesHelper
  # Past three, « +N » opens « Ma fiche », where they are all listed; the concentration, wide, takes the room of two
  STATES_SHOWN = 3

  # The conditions on one reserved line, the concentration first (the player ends it there), then « +N »
  def player_turn_states(character)
    states = [player_turn_concentration(character), player_turn_active_stance(character),
              *character_condition_chips(character)].compact
    shown = character.concentration_spell.present? ? STATES_SHOWN - 1 : STATES_SHOWN
    { shown: states.first(shown), more: [states.size - shown, 0].max }
  end

  # In the game master's window (token given), « +N » opens the sheet of the fighter where its portrait does: a
  # player's sheet, or the window of the creature on its place (CombatStrip.place_key)
  def player_turn_states_sheet(character, token)
    game_table = character.game_table
    return [game_table_character_sheet_path(game_table, character), GameRoomHelper::SHEET_FRAME] if character.pc?

    [edit_game_table_npc_path(game_table, character, place: CombatStrip.place_key(character, token)),
     GameTables::NpcDialogHelper::NPC_FRAME]
  end

  private

  # Ended from its cross, asked first, like the badge it replaces (game_rooms/vitals/_concentration_badge)
  def player_turn_concentration(character)
    spell = character.concentration_spell
    return unless spell

    { tone: :held, label: t("game_rooms.player_turn_card.concentration"), details: spell,
      end_path: game_table_character_vital_concentration_path(character.game_table, character),
      end_label: t("game_rooms.vitals.concentration.end_on", spell:),
      end_question: t("game_rooms.vitals.concentration.end_confirm", spell:),
      end_button: t("game_rooms.vitals.concentration.end_button") }
  end

  # The rage while it lasts, ended from its cross (game_rooms/vitals/_stance takes it)
  def player_turn_active_stance(character)
    stance = character.active_stance
    return unless stance

    label = stance["label"]
    { tone: :held, label:, end_path: game_table_character_vital_stance_path(character.game_table, character),
      end_label: t("game_rooms.vitals.stance.end", stance: label),
      end_question: t("game_rooms.vitals.stance.end_confirm", stance: label),
      end_button: t("game_rooms.vitals.stance.end_button") }
  end

  def character_condition_chips(character)
    character.condition_entries.map do |condition|
      { tone: :told, label: condition["label"], details: condition_chip_details(condition) }
    end
  end

  def condition_chip_details(condition)
    [condition["level"], condition["source_name"]].compact.join(" · ").presence
  end
end
