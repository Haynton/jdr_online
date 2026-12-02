# What the page « Préparer ma campagne » shows depends on its template: without a bestiary nor spells and items
# (« Plateau libre »), no tile for them, and a sentence that does not name them (TablePreparation#tabs)
module GameTables
  module PreparationPageHelper
    # The tiles side by side from 1280 px, by the number of tabs of the table: its tabs, then « Règles »
    TILES_GRID_CLASSES = {
      3 => "grid grid-cols-2 gap-3 xl:grid-cols-4",
      2 => "grid grid-cols-2 gap-3 xl:grid-cols-3"
    }.freeze

    def preparation_tiles_grid_classes(preparation)
      TILES_GRID_CLASSES.fetch(preparation.tabs.size)
    end

    # The sentence under the title: it names the bestiary, the spells and the items only when the template has some
    def preparation_subtitle(preparation)
      key = preparation.offers_bestiary? || preparation.offers_catalog? ? "subtitle" : "subtitle_without_catalog"
      t("game_tables.preparations.show.#{key}")
    end
  end
end
