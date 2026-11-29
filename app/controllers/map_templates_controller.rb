# The maps of a game master (« Mes cartes »): the list, a new map in one click, then its page, the map editor, where it
# is renamed, resized, drawn and deleted. Only the owner sees, changes or deletes a map: 404 for anyone else
class MapTemplatesController < ApplicationController
  before_action :set_own_map, only: %i[edit update destroy]

  # The map editor on the whole screen, without the navigation of the app (decision of 29 November: the side
  # navigation, now clear, lay over its bar), like the creation of a table; « Mes cartes » keeps the navigation
  layout "table_creation", only: %i[edit update]

  # The map changed last first, right after « Créer une carte » (Anthony's request: the map one is working on is found
  # at once); a stroke, a picture or a new name changes it
  def index
    @map_templates = current_user.map_templates.order(updated_at: :desc, id: :desc)
  end

  # « Créer une carte » opens the editor at once (Anthony's request): a map named « Nouvelle carte », of the default
  # size, renamed and resized in the bar of the editor. The page of the new map shows it: the message is for screen
  # readers only
  # Started from a map ready to use (preset:, one of MapPresets::OFFERED_KEYS): its name, its grid and its drawing
  def create
    map_template = current_user.map_templates.create!(new_map_attributes)
    redirect_to edit_map_template_path(map_template),
                flash: { screen_reader_notice: t(".created", name: map_template.name) }
  end

  def edit
  end

  # The field already shows what was saved: the message is for screen readers only
  def update
    if @map_template.update(name_params)
      return redirect_to(edit_map_template_path(@map_template), flash: { screen_reader_notice: t(".renamed") })
    end

    render :edit, status: :unprocessable_content
  end

  # The list no longer shows it: the message is for screen readers only
  def destroy
    @map_template.destroy!
    redirect_to map_templates_path, flash: { screen_reader_notice: t(".deleted", name: @map_template.name) }
  end

  private

  def new_map_attributes
    preset = MapPresets.find(params[:preset]) if MapPresets::OFFERED_KEYS.include?(params[:preset])
    return { name: t(".default_name") } unless preset

    { name: t("map_templates.presets.#{preset.key}.name"), columns: preset.columns, rows: preset.rows,
      layout: preset.layout }
  end

  def set_own_map
    @map_template = current_user.map_templates.find(params[:id])
  end

  def name_params
    params.expect(map_template: [:name])
  end
end
