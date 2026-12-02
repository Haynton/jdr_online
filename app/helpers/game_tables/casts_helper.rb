# The list of the NPCs and enemies of a table (game_tables/casts): what it offers depends on its template, which may
# have no bestiary (« Plateau libre »: TablePreparation#offers_bestiary?)
module GameTables
  module CastsHelper
    # Without a bestiary, creating one is the only way: the main button
    def cast_create_button_variant(preparation)
      preparation.offers_bestiary? ? :secondary : :primary
    end

    def cast_empty_message(preparation)
      key = preparation.offers_bestiary? ? "empty" : "empty_without_bestiary"
      t("game_tables.casts.edit.#{key}")
    end
  end
end
