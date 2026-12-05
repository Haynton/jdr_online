# A weapon of the game given to an NPC or an enemy from the tab « Fiche » of its window (decision of Anthony,
# 5 December: « Arme du jeu → attaque + objet »): its line of attack, worked out from the sheet of the creature
# (CharacterSheets::CreatureWeaponAttack), added after its other attacks, and the weapon put into its inventory (one
# more when it already carries one). A weapon the table does not offer is a 404; a template that does not say how the
# attack is worked out (creature_weapon_attacks) or has no field of attacks gives nothing
module Catalogs
  class WeaponGivenToCreature
    def initialize(creature)
      @creature = creature
      @game_table = creature.game_table
    end

    def call(weapon_key)
      weapon = CreatureWeapons.offered(@game_table).find_by!(key: weapon_key)
      field = attacks_field
      return unless field && @game_table.creature_weapon_attacks

      @creature.transaction do
        add_attack(field, CharacterSheets::CreatureWeaponAttack.new(@creature).call(weapon))
        carry(weapon)
      end
    end

    private

    def attacks_field
      @game_table.npc_sheet_fields.find { |field| field["type"] == FieldTypes::Attacks::KEY }
    end

    def add_attack(field, line)
      sheet = @creature.sheet.to_h
      @creature.update!(sheet: sheet.merge(field["key"] => Array(sheet[field["key"]]) + [line]))
    end

    def carry(weapon)
      carried = @creature.inventory_items.find_by(key: weapon.key)
      return carried.change_quantity(1) if carried

      @creature.inventory_items << InventoryItem.from_entry(weapon, quantity: 1)
    end
  end
end
