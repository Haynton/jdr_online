# Copies a creature of the bestiary (a catalog entry of kind monster, as the table offers it: Catalogs::TableCatalog)
# into a game table, as enemies of its own (characters of kind monster), which the game master may change without
# touching the bestiary. As many as asked, each a creature with its own sheet (docs/fiches-creatures.md, decision of
# Anthony, 5 December: the bestiary takes a quantity), all named like the entry: the board tells them apart (numbers
# for the players, letters for the game master). Hidden from the players until the game master shows them (an
# encounter stays a surprise). Only the values the NPC sheet of the table declares are kept: a template changed since
# the table copied it may have others. Each gets the weapons of its attacks in its inventory (Catalogs::CreatureWeapons)
module Catalogs
  class CreatureCopier
    QUANTITY_MAX = 20

    def initialize(game_table)
      @game_table = game_table
    end

    # The enemies saved, from one to QUANTITY_MAX, or raises ActiveRecord::RecordNotFound for a creature the table
    # does not offer
    def call(creature_key, quantity: 1)
      creature = TableCatalog.new(@game_table).entries("monster").find_by!(key: creature_key)
      attributes = { kind: :monster, name: creature.name.first(Character::NAME_MAX_LENGTH), visible_to_players: false,
                     sheet: creature.properties.slice(*npc_field_keys) }
      @game_table.transaction do
        Array.new(quantity.clamp(1, QUANTITY_MAX)) do
          @game_table.characters.create!(attributes).tap { |creature| CreatureWeapons.new(@game_table).call(creature) }
        end
      end
    end

    private

    def npc_field_keys
      @game_table.npc_sheet_fields.pluck("key")
    end
  end
end
