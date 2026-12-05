module GameTables
  module GameMaps
    # A creature of the bestiary the table offers, copied into the table at each token the game master puts on a map
    # in the editor, each token a creature of its own (Anthony's decisions: any creature, not only those added at the
    # step "PNJ et ennemis"; one creature, one sheet, docs/fiches-creatures.md;
    # Catalogs::CreatureCopier, numbered like at that step). Answers the copy for the editor, which puts its token and
    # saves the map itself. Only on a map of a table of the game master (DrawnMapOfTable), a creature the table
    # offers (404 otherwise). The list « PNJ et ennemis » of the game room follows (NpcListSender)
    class CreaturesController < ApplicationController
      include DrawnMapOfTable

      def create
        character = Catalogs::CreatureCopier.new(@game_table).call(params.expect(:key))
        NpcListSender.new(@game_table).call
        render json: { id: character.id, name: character.name, kind: character.kind }, status: :created
      end
    end
  end
end
