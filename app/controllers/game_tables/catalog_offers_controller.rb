# The switch of a line of the step "Spells and items": offers the entry to the players or turns it off for the table
# (Catalogs::OfferedEntriesUpdater). Back to the page of the list (the step or « Préparer ma campagne »), refreshed
# by morphing where it was
module GameTables
  class CatalogOffersController < ApplicationController
    include TableOfGameMaster

    def update
      kind = Catalogs::TableCustomizations.kind_from(params[:kind])
      Catalogs::OfferedEntriesUpdater.new(@game_table, kind: kind)
                                     .call(params[:catalog_entry_key], offered: params[:offered] == "1")
      redirect_back_or_to game_table_preparation_path(@game_table, tab: "catalog", kind: kind)
    end
  end
end
