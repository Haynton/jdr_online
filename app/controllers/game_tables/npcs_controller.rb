# One NPC or enemy of a table (a character of kind npc or monster), in a window over the step "NPCs and enemies"
# (GameTables::NpcDialogHelper): its name, what it is (an NPC or an enemy), the notes of the game master, then every
# value of the NPC sheet the template declares, checked by their types (CharacterSheetValidator). Saved in the window,
# the list behind is refreshed and the window closes; refused, the errors stay in it.
# From the bestiary (catalog_key), a creature is copied in one click (Catalogs::CreatureCopier): the list behind is
# replaced and the bestiary stays open, to add several. An NPC is hidden from the players (visible_to_players): the
# game room will show it when it is met
module GameTables
  class NpcsController < ApplicationController
    include TableOfGameMaster
    include NpcDialogHelper
    include VariesOnTurboFrame

    before_action :set_npc, only: %i[edit update destroy]

    def new
      @npc = npc_to_create
    end

    def create
      return add_from_bestiary if params[:catalog_key].present?

      @npc = npc_to_create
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

    # A new NPC, or the copy of one put as copies, made one of a kind (copy_of, from the panel of the game room:
    # OneOfAKindNpcCopier), kept in the form until it is saved
    def npc_to_create
      return new_npc if params[:copy_of].blank?

      @copied_npc = @game_table.npcs.find(params[:copy_of])
      OneOfAKindNpcCopier.new(@copied_npc).call
    end

    # Hidden from the players until the game master shows it (the column says shown, as for a player character)
    def new_npc
      @game_table.characters.build(kind: :npc, visible_to_players: false)
    end

    # Only the NPCs and enemies of the table: never a player character
    def set_npc
      @npc = @game_table.npcs.find(params[:id])
    end

    def save_npc(form_action)
      @npc.assign_attributes(npc_attributes)
      return show_list if @npc.save

      render form_action, status: :unprocessable_content
    end

    # What was sent. The values of the sheet are converted by the type of their field (CharacterSheets::Builder), as on
    # a player character sheet. One of a kind or put as copies is chosen at its creation only (decision of 30
    # November): a character one of a kind never holds two tokens, none is ever taken away by a change
    def npc_attributes
      attributes = npc_params.slice(:name, :gm_notes).to_h
      attributes[:kind] = npc_params[:kind] if Character::GAME_MASTER_KINDS.include?(npc_params[:kind])
      attributes[:sheet] = submitted_sheet if npc_params.key?(:sheet)
      attributes.merge(creation_attributes)
    end

    # Given at its creation only: how it stands on the board, and its picture, framed in the window and sent with the
    # rest (game_tables/npcs/_new_picture); once saved, its picture is changed apart (NpcAvatarsController)
    def creation_attributes
      return {} unless @npc.new_record?

      npc_params.slice(:one_of_a_kind, :avatar).to_h.compact_blank.symbolize_keys
    end

    def submitted_sheet
      CharacterSheets::Builder.new(fields: @game_table.npc_sheet_fields, submitted_values: npc_params[:sheet]).call
    end

    def npc_params
      params.fetch(:npc, {}).permit(:name, :kind, :gm_notes, :one_of_a_kind, :avatar, sheet: {})
    end

    # The bestiary stays open: the list behind is replaced, and the window says what was added (for screen readers).
    # The list of the step or the one of the panel of the game room, whichever the page has, and the tiles of « Préparer
    # ma campagne » (what the table holds): Turbo leaves out a target the page does not hold
    def add_from_bestiary
      npc = Catalogs::CreatureCopier.new(@game_table).call(params[:catalog_key])
      notice = t(".added", name: npc.name)
      return render(turbo_stream: bestiary_streams(notice)) if bestiary_in_dialog?

      redirect_to game_table_preparation_path(@game_table, tab: "npcs"), notice: notice
    end

    def bestiary_streams(notice)
      [
        turbo_stream.replace("cast-list", partial: "game_tables/casts/list", locals: { npcs: @game_table.npcs }),
        turbo_stream.replace("game-room-npc-list", partial: "game_rooms/panels/npc_list",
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

    # In the window: the list behind is drawn again, where it was. Opened directly: back to the list
    def show_list
      return render(turbo_stream: turbo_stream.refresh(request_id: nil)) if npc_in_dialog?

      redirect_to game_table_preparation_path(@game_table, tab: "npcs")
    end
  end
end
