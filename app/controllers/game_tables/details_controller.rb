# The first step of a draft: name, description, cover, sheet template, taken up again while the table is a draft
# (Continue: the invitation). Changing the template copies the new one into the table. Once the table is ready, what
# this step asks is changed in the section General of the window of its settings (decision of 29 November): this
# page leads there
module GameTables
  class DetailsController < ApplicationController
    include TableOfGameMaster
    include GameTableDetails

    layout "table_creation"
    before_action :leave_a_ready_table
    before_action :set_available_sheet_templates

    def edit
    end

    def update
      @game_table.assign_attributes(game_table_details_params)
      @game_table.use_sheet_template(chosen_sheet_template)
      return render :edit, status: :unprocessable_content unless @game_table.save(context: :details)

      @game_table.reach_creation_step(GameTable.next_creation_step("details"))
      # For screen readers only: the next step shows
      redirect_to game_table_summary_path(@game_table), flash: { screen_reader_notice: t(".saved") }
    end

    private

    def leave_a_ready_table
      redirect_to game_table_table_setting_path(@game_table, "general") unless @game_table.draft?
    end
  end
end
