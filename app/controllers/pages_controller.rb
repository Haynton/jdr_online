class PagesController < ApplicationController
  skip_before_action :authenticate_user!, only: [:home]

  # The home page is for visitors: a signed in user goes to their tables
  def home
    return redirect_to game_tables_path if user_signed_in?

    @sheet_templates = SheetTemplate.predefined.where(locale: I18n.locale.to_s).order(:name)
    @fanned_spells_template = @sheet_templates.find_by(icon: HomePageHelper::FANNED_SPELLS_TEMPLATE_ICON)
    @fanned_spells = fanned_spells_of(@fanned_spells_template)
  end

  private

  def fanned_spells_of(sheet_template)
    return {} unless sheet_template

    CatalogEntry.spells.where(sheet_template:, key: HomePageHelper::FANNED_SPELL_KEYS).index_by(&:key)
  end
end
