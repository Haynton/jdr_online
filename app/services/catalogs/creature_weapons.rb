# The weapons of a creature copied from the bestiary put into its inventory (decision of Anthony, 5 December: « il doit
# au moins avoir ses armes dans son inventaire »): for each of its attacks named like a weapon the table offers
# (« Cimeterre », « Arc court »; the note of a shape, « (forme humanoïde ou hybride) », left out), a real copy of that
# item, one of each, which the game master may then take away or give. Natural attacks (« Morsure », « Griffe ») name
# no item and give nothing; nor does an item that is not a weapon (an attack « Chaîne » is not the chain of the gear),
# nor a weapon it already carries (the creatures copied before, given theirs by a migration). Its attacks still come
# from its sheet, never from what it carries
module Catalogs
  class CreatureWeapons
    SHAPE_NOTE = /\s*\([^)]*\)\z/

    # The weapons the table offers (items with a kind of weapon), by name: also the list of « Arme du jeu » in the form
    # of a creature (Catalogs::WeaponGivenToCreature)
    def self.offered(game_table)
      TableCatalog.new(game_table).entries("item").where("properties ? 'weapon_kind'").order(:name)
    end

    def initialize(game_table)
      @game_table = game_table
    end

    def call(creature)
      names = attack_names(creature)
      return if names.empty?

      carried_keys = creature.inventory_items.pluck(:key)
      new_weapons = weapons(names).reject { |weapon| carried_keys.include?(weapon.key) }
      new_weapons.each { |weapon| creature.inventory_items << InventoryItem.from_entry(weapon, quantity: 1) }
    end

    # The names of the lines of its fields of attacks (FieldTypes::Attacks), as the table's NPC sheet declares them, in
    # lower case, without the note of a shape: also the weapons « En main » of its inventory (NpcDialogHelper)
    def attack_names(creature)
      attack_fields = @game_table.npc_sheet_fields.select { |field| field["type"] == FieldTypes::Attacks::KEY }
      attack_lines = attack_fields.flat_map { |field| Array(creature.sheet.to_h[field["key"]]) }
      attack_lines.filter_map { |line| line["name"].presence&.sub(SHAPE_NOTE, "")&.downcase }.uniq
    end

    private

    def weapons(names)
      self.class.offered(@game_table).where("LOWER(name) IN (?)", names).uniq { |weapon| weapon.name.downcase }
    end
  end
end
