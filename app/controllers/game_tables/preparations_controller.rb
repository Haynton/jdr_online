# The page « Préparer ma campagne » (decision of 29 November): what a table adds to its template, prepared whenever
# the game master wants, a draft or a table ready. Four tiles: its NPCs and enemies, its spells and items, its maps
# (one tab each, ?tab=, the content of the steps of the creation), and its rules, which open the window of its
# settings. Each window saves as it is used and refreshes this page by morphing. Its game master only
# (TableOfGameMaster: 404 for anyone else)
module GameTables
  class PreparationsController < ApplicationController
    include TableOfGameMaster

    # Each tab and what it reads, written in full: a search for a method finds who calls it
    TAB_LOADERS = { "npcs" => :load_npcs, "catalog" => :load_catalog, "maps" => :load_maps }.freeze

    def show
      @tab = TAB_LOADERS.key?(params[:tab]) ? params[:tab] : TAB_LOADERS.keys.first
      @preparation = TablePreparation.new(@game_table)
      @participation = current_user.participations.find_by!(game_table: @game_table)
      @table_settings_sections = TableSettingsSections.new(@game_table)
      send(TAB_LOADERS.fetch(@tab))
    end

    private

    def load_npcs
      @npcs = @game_table.npcs
    end

    # The same lists as the step « Sorts et objets » (GameTables::CatalogsController)
    def load_catalog
      @catalog_kind = CatalogsController.kind_from(params[:kind])
      @customizations = Catalogs::TableCustomizations.new(@game_table).list(@catalog_kind)
      @offered_count = Catalogs::TableCatalog.new(@game_table).entries(@catalog_kind).count
      @characters_to_update_count = Catalogs::CharacterCopiesUpdater.new(@game_table).characters_to_update.size
    end

    def load_maps
      @game_maps = @game_table.game_maps.with_attached_image
    end
  end
end
