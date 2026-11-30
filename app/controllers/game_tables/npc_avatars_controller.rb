module GameTables
  class NpcAvatarsController < ApplicationController
    include TableOfGameMaster

    before_action :set_npc

    def update
      changed = @npc.change_avatar(params.dig(:character, :avatar))
      @npc.send_new_look_to_players if changed
      respond_with_picker(error: (@npc.errors.messages_for(:avatar).first unless changed))
    end

    def destroy
      @npc.remove_avatar
      @npc.send_new_look_to_players
      respond_with_picker(error: nil)
    end

    private

    def set_npc
      @npc = @game_table.npcs.find(params[:npc_id])
    end

    def respond_with_picker(error:)
      picker = helpers.npc_avatar_picker(@npc.reload, error: error)
      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: turbo_stream.replace("npc-avatar-body", partial: "shared/avatar_picker_body",
                                                                       locals: { picker: picker }),
                 status: error ? :unprocessable_content : :ok
        end
        format.html { redirect_to edit_game_table_npc_path(@game_table, @npc), alert: error }
      end
    end
  end
end
