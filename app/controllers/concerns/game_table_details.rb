# The first step of the creation of a table (name, description, cover, sheet template), shared by the new table
# form (GameTablesController) and the form of a draft (GameTables::DetailsController). Each controller declares
# its own before_action :set_available_sheet_templates: a list of actions here would name some it does not have
module GameTableDetails
  extend ActiveSupport::Concern

  # What the first step of the creation and the section General of the settings send
  DETAILS_ATTRIBUTES = %i[name description cover_image custom_cover remove_custom_cover].freeze

  private

  def game_table_details_params
    params.expect(game_table: DETAILS_ATTRIBUTES)
  end

  # Looked up only among the templates the user may pick: the id of another game master's template
  # counts as no choice at all, and the form asks for one
  def chosen_sheet_template
    SheetTemplate.pickable_for_a_table_by(current_user).find_by(id: params.dig(:game_table, :sheet_template_id))
  end

  # The predefined templates first (no owner), then the user's own, in every language: the selector « Langue de la
  # partie » shows those of one language. PostgreSQL puts the empty values last in an ascending order: nulls_first,
  # or the templates of the game master came before « Fantasy héroïque »
  def set_available_sheet_templates
    by_owner = SheetTemplate.arel_table[:owner_id].asc.nulls_first
    @available_sheet_templates = SheetTemplate.pickable_for_a_table_by(current_user).order(by_owner, :name)
  end
end
