# The page « Préparer ma campagne » (decision of 29 November): what a table adds to its template, prepared whenever
# the game master wants, a draft or a table ready. Four tiles: its NPCs and enemies, its spells and items, its maps
# (one tab each, ?tab=, the content of the steps of the creation), and its rules, which open the window of its
# settings. Each window saves as it is used and refreshes this page by morphing. Its game master only
# (TableOfGameMaster: 404 for anyone else).
# For a draft, the last step of its creation, on the whole screen (layouts/table_creation): « Terminer la création »
# makes the table ready and shows the step again (?finished), where « Rejoindre la partie » now opens the game room.
# For a table ready, a page of the app, opened from « Mes tables »
module GameTables
  class PreparationsController < ApplicationController
    include TableOfGameMaster

    # Each tab and what it reads, written in full: a search for a method finds who calls it
    TAB_LOADERS = { "npcs" => :load_npcs, "catalog" => :load_catalog, "maps" => :load_maps }.freeze

    layout :preparation_layout

    def show
      @preparation = TablePreparation.new(@game_table)
      @tab = @preparation.tabs.include?(params[:tab]) ? params[:tab] : @preparation.tabs.first
      @participation = current_user.participations.find_by!(game_table: @game_table)
      @table_settings_sections = TableSettingsSections.new(@game_table)
      send(TAB_LOADERS.fetch(@tab))
    end

    # « Terminer la création »: the table is ready, its players may join it. Its message floats: nothing else says it
    def update
      @game_table.finish_creation! if @game_table.draft?
      redirect_to game_table_preparation_path(@game_table, finished: 1), notice: t(".finished")
    end

    private

    # The last step of the creation: a draft, or the table just finished (its buttons say it is ready)
    def in_creation?
      @game_table.draft? || params[:finished].present?
    end
    helper_method :in_creation?

    def preparation_layout
      in_creation? ? "table_creation" : "application"
    end

    def load_npcs
      @npcs = @game_table.npcs
    end

    # What the game master customizes of the catalog of the template (Catalogs::TableCustomizations)
    def load_catalog
      @catalog_kind = Catalogs::TableCustomizations.kind_from(params[:kind])
      @customizations = Catalogs::TableCustomizations.new(@game_table).list(@catalog_kind)
      @offered_count = Catalogs::TableCatalog.new(@game_table).entries(@catalog_kind).count
      @characters_to_update_count = Catalogs::CharacterCopiesUpdater.new(@game_table).characters_to_update.size
    end

    def load_maps
      @game_maps = @game_table.game_maps.with_attached_image
    end
  end
end
