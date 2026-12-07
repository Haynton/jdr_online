# One NPC or enemy of a table (a character of kind npc or monster), in a window over the step "NPCs and enemies"
# (GameTables::NpcDialogHelper): its name, what it is (an NPC or an enemy), the notes of the game master, then every
# value of the NPC sheet the template declares, checked by their types (CharacterSheetValidator). Saved in the window,
# the list behind is refreshed and the window closes; refused, the errors stay in it. From the bestiary (catalog_key), a
# creature is copied in one click, as many times as the quantity of its line (Catalogs::CreatureCopier, one sheet each):
# the list behind is replaced and the bestiary stays open, to add others. An NPC is hidden from the players
# (visible_to_players): the game room will show it when it is met. Opened from the game room (place: the key of its
# place in the strip of the fighters, CombatStrip; in_room: from the panel « Personnages »), the window has its tabs
# (game_tables/npcs/_window_tabs), placed on the board or not. « Ajouter » beside « Arme du jeu » saves the form, then
# gives the creature the weapon chosen (Catalogs::WeaponGivenToCreature: its attack and the item) and opens the form
# again, the window staying
module GameTables
  class NpcsController < ApplicationController
    include TableOfGameMaster
    include NpcDialogHelper
    include VariesOnTurboFrame
    include AnswersInTheRoom

    before_action :set_npc, only: %i[edit update destroy]
    before_action :set_fighter_group, only: %i[edit update]

    def new
      @npc = new_npc
    end

    def create
      return add_from_bestiary if params[:catalog_key].present?

      @npc = new_npc
      save_npc(:new)
    end

    def edit
    end

    def update
      save_npc(:edit)
    end

    def destroy
      @npc.destroy!
      show_list
    end

    private

    # Hidden from the players until the game master shows it (the column says shown, as for a player character)
    def new_npc
      @game_table.characters.build(kind: :npc, visible_to_players: false)
    end

    # Only the NPCs and enemies of the table: never a player character
    def set_npc
      @npc = @game_table.npcs.find(params[:id])
    end

    # Opened from the game room (place: from its place in the strip of the fighters; in_room: from the panel
    # « Personnages »), the window always has its three tabs (decision of Anthony, 5 December): its place on the
    # board, or one of its own when it is not placed (CombatStrip#creature_group)
    def set_fighter_group
      return if params[:place].blank? && params[:in_room].blank?

      @game_room = GameRoom.new(@game_table.participations.find_by!(user: current_user))
      @fighter_group = CombatStrip.new(@game_room).creature_group(@npc, place: params[:place])
    end

    def save_npc(form_action)
      @npc.assign_attributes(npc_attributes)
      return render(form_action, status: :unprocessable_content) unless @npc.save
      return give_weapon if params[:give_weapon]

      show_list
    end

    # Nothing chosen: the form saved, opened again
    def give_weapon
      Catalogs::WeaponGivenToCreature.new(@npc).call(params[:weapon_key]) if params[:weapon_key].present?
      redirect_to edit_game_table_npc_path(@game_table, @npc, place: @fighter_group&.key, tab: "sheet",
                                                              weapon_given: 1), status: :see_other
    end

    # What was sent. The values of the sheet are converted by the type of their field (CharacterSheets::Builder), as on
    # a player character sheet
    def npc_attributes
      attributes = npc_params.slice(:name, :gm_notes).to_h
      attributes[:kind] = npc_params[:kind] if Character::GAME_MASTER_KINDS.include?(npc_params[:kind])
      attributes[:sheet] = submitted_sheet if npc_params.key?(:sheet)
      attributes.merge(creation_attributes)
    end

    # Given at its creation only: its picture, framed in the window and sent with the rest (game_tables/npcs/
    # _new_picture); once saved, its picture is changed apart (NpcAvatarsController)
    def creation_attributes
      return {} unless @npc.new_record?

      npc_params.slice(:avatar).to_h.compact_blank.symbolize_keys
    end

    # A creature in play keeps what play changed (its hit points left: CharacterSheets::InPlayValues)
    def submitted_sheet
      fields = @game_table.npc_sheet_fields
      sheet = CharacterSheets::Builder.new(fields: fields, submitted_values: npc_params[:sheet]).call
      return sheet if @npc.new_record?

      CharacterSheets::InPlayValues.new(fields: fields, previous_sheet: @npc.sheet, submitted_sheet: sheet).call
    end

    def npc_params
      params.fetch(:npc, {}).permit(:name, :kind, :gm_notes, :avatar, sheet: {})
    end

    # The bestiary stays open: the list behind is replaced, and the window says what was added (for screen readers).
    # The list of the step or the one of the panel of the game room, whichever the page has, and the tiles of « Préparer
    # ma campagne » (what the table holds): Turbo leaves out a target the page does not hold
    def add_from_bestiary
      npcs = Catalogs::CreatureCopier.new(@game_table).call(params[:catalog_key], quantity: params[:quantity].to_i)
      notice = t(".added", name: npcs.first.name, count: npcs.size)
      return render(turbo_stream: bestiary_streams(notice)) if bestiary_in_dialog?

      redirect_to game_table_preparation_path(@game_table, tab: "npcs"), notice: notice
    end

    def bestiary_streams(notice)
      [
        turbo_stream.replace("cast-list", partial: "game_tables/casts/list", locals: { npcs: @game_table.npcs }),
        turbo_stream.replace(NpcListSender::LIST_ID, partial: "game_rooms/panels/npc_list",
                                                     locals: { game_table: @game_table, npcs: @game_table.npcs }),
        preparation_tiles_stream,
        turbo_stream.update("bestiary-status", notice)
      ]
    end

    def preparation_tiles_stream
      locals = { game_table: @game_table, current_tab: "npcs", preparation: TablePreparation.new(@game_table),
                 table_settings_sections: TableSettingsSections.new(@game_table) }
      turbo_stream.replace("preparation-tiles", partial: "game_tables/preparations/tiles", locals: locals)
    end

    # In the window: the list behind is drawn again, where it was; in the game room, only what shows the creatures (it
    # never loads again). Opened directly: back to the list
    def show_list
      return show_the_creatures_in_the_room if npc_in_dialog? && opened_from_the_game_room?
      return render(turbo_stream: turbo_stream.refresh(request_id: nil)) if npc_in_dialog?

      redirect_to game_table_preparation_path(@game_table, tab: "npcs")
    end

    def show_the_creatures_in_the_room
      CreatureChangesSender.new(@game_table).call
      render turbo_stream: []
    end
  end
end
