# The window of the settings of a table (decision of 29 November: the settings out of the creation, in a window with a
# section by theme, like the settings of the account). One section at a time (TableSettingsSections): opened from the
# gear of « Mes tables » into the frame of its window (game_tables/table_settings/_dialog), a whole page when opened
# directly. Its game master only, a draft or a table ready (TableOfGameMaster: 404 for anyone else).
# Each change saves at once (auto_submit_controller.js): the answer only tells screen readers that it is saved, so that
# the section is not drawn again under the cursor; it is drawn again when the template of a draft changes (the
# sections of rules follow the template), and with its errors when a change is refused
module GameTables
  class TableSettingsController < ApplicationController
    include TableOfGameMaster
    include TableSettingsParams
    include GameTableDetails
    include VariesOnTurboFrame

    before_action :set_section
    before_action :set_available_sheet_templates

    def show
      load_the_participants if @section == "players"
      @player_invitation = PlayerInvitation.new(game_table: @game_table)
    end

    def update
      raise ActiveRecord::RecordNotFound unless @sections.editable?(@section)

      assign_section_params
      return render :show, status: :unprocessable_content unless save_section

      respond_to do |format|
        format.turbo_stream { render turbo_stream: saved_stream }
        format.html do
          redirect_to game_table_table_setting_path(@game_table, @section), flash: { screen_reader_notice: t(".saved") }
        end
      end
    end

    private

    def set_section
      @sections = TableSettingsSections.new(@game_table)
      @section = params[:section]
      raise ActiveRecord::RecordNotFound unless @sections.include?(@section)
    end

    # Their avatars and usernames without a query per player, as on the summary of the creation
    def load_the_participants
      @game_table = GameTable.with_participants.find(@game_table.id)
    end

    def assign_section_params
      return assign_details if @section == "general"

      @game_table.assign_attributes(table_rules_params)
    end

    # The template is chosen on a draft only (decision: the characters are made with it); copied again only when it
    # changes, not at each change of the name or the cover. Changed, the section is drawn again (@template_changed)
    def assign_details
      @game_table.assign_attributes(params.fetch(:game_table, {}).permit(*GameTableDetails::DETAILS_ATTRIBUTES))
      template = chosen_sheet_template
      return unless @game_table.draft? && template && template.id != @game_table.sheet_template_id

      @game_table.use_sheet_template(template)
      @template_changed = true
    end

    # The template is required on a draft, as on the first step of the creation
    def save_section
      @section == "general" && @game_table.draft? ? @game_table.save(context: :details) : @game_table.save
    end

    def saved_stream
      return turbo_stream.update("table-settings-status", t(".saved")) unless @template_changed

      @sections = TableSettingsSections.new(@game_table)
      @player_invitation = PlayerInvitation.new(game_table: @game_table)
      # Morphed, not replaced: the section that scrolls stays the same element, and the window stays where the game
      # master was, at the row of the templates (Anthony's report of 30 November: it went back to its top)
      turbo_stream.update("table_settings", partial: "game_tables/table_settings/frame_content", method: :morph)
    end
  end
end
