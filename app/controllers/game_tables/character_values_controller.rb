# The tab « Fiche » of the window of a player's character, for the game master of the table only (anyone else gets a
# 404; decisions of Anthony, 6 December): the scores of its abilities and the notes of the game master
# (CharacterSheets::GameMasterValues). Saved, the window opens again on its tab, the rooms of the table are refreshed
# (the modifiers, the bonuses, the armour class and the hit points worked out again), the game master's own included,
# and a line tells the game master and that player alone what changed. Refused, the window shows the errors
module GameTables
  class CharacterValuesController < ApplicationController
    include TableOfGameMaster
    include VariesOnTurboFrame

    SHEET_TAB = CharacterWindowTabsHelper::SHEET

    def update
      @character = @game_table.characters.pc.find(params[:id])
      changed_scores = CharacterSheets::GameMasterValues.new(@character, **submitted_values).call
      return show_errors unless changed_scores

      record(changed_scores)
      # Without the id of this request: the room of the game master is refreshed too, its window kept open
      Turbo.with_request_id(nil) { Turbo::StreamsChannel.broadcast_refresh_to(@game_table) }
      redirect_to game_table_character_sheet_path(@game_table, @character, tab: SHEET_TAB), status: :see_other
    end

    private

    def submitted_values
      values = params.fetch(:character_values, {}).permit(:gm_notes, sheet: {})
      { submitted_sheet: values[:sheet], gm_notes: values[:gm_notes] }
    end

    # « Force 15 → 17 · Constitution 14 → 16 »: the labels of the template, numbers around them
    def record(changed_scores)
      return if changed_scores.empty?

      changes = changed_scores.map { |label, before, after| "#{label} #{before} → #{after}" }.join(" · ")
      game_master = @game_table.participations.find_by!(user: current_user)
      ChatMessage.record_event(@game_table, :sheet_values_changed, between: [game_master, @character.participation],
                                                                   character: @character.name, changes: changes)
    end

    def show_errors
      params[:tab] = SHEET_TAB
      @game_master = true
      @game_room = GameRoom.new(@game_table.participations.find_by!(user: current_user))
      @fighter_group = CombatStrip.new(@game_room).groups.find { |group| group.key == "character-#{@character.id}" }
      render "game_tables/character_sheets/show", status: :unprocessable_content
    end
  end
end
