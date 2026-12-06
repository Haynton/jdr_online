# Every spell of a table, read by the game master from the bar of tools of the game room (decision of Anthony,
# 6 December: « un bouton pour ouvrir le grimoire entier de sort pour le MJ », « même fenêtre que pour organiser ses
# sorts mais sans pouvoir les sélectionner, juste lire les cartes et effets »): the cards of « Changer mes sorts »
# (GameTables::SpellChoicesController), one part per level (SpellCardRowsHelper#grimoire_spell_card_rows), none to
# pick, each read big. Only the game master of the table; anyone else gets a 404
module GameTables
  class GrimoiresController < ApplicationController
    include TableOfGameMaster
    include VariesOnTurboFrame

    def show
    end
  end
end
