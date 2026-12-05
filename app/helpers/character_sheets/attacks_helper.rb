# The attacks of an NPC or a monster (FieldTypes::Attacks), one line each (character_sheets/fields/_attacks and
# _attack_line), added and removed in the page by repeated_lines_controller.js
module CharacterSheets
  module AttacksHelper
    # The placeholder of the position of a line added in the page (repeated_lines_controller.js replaces it)
    NEW_LINE_INDEX = "NEW_LINE".freeze
    # Where each part of an attack sits on its card: the name across on a phone, then two by two; on one line from
    # 512 px of card (name, bonus to hit, damage, range; « Retirer » sits in its corner)
    ATTACK_PART_CLASSES = { "name" => "col-span-2 @lg:col-span-1", "to_hit" => "", "damage" => "",
                            "range" => "col-span-2 @lg:col-span-1" }.freeze
    # Each attack a card in the Art Deco of the creation (decision of Anthony, 5 December: « mettre mieux en avant
    # chaque bloc d'attaque »), a gold diamond astride its top edge, as the score of an ability card (the stepped
    # corners were tried first: hidden under its fields, the card has no margin for them)
    ATTACK_CARD_CLASSES = "@container relative mt-2 rounded-[10px] border border-line bg-surface px-4 pt-4 pb-4".freeze
    ATTACK_DIAMOND_CLASSES = "absolute -top-1.5 left-5 size-3 rotate-45 rounded-[2px] border border-brass " \
                             "bg-primary-soft".freeze

    def attack_part_classes(part)
      ATTACK_PART_CLASSES.fetch(part)
    end

    # The weapons of the game a creature saved may be given as an attack (character_sheets/fields/_attacks), as
    # [name, key]; none for a new one, or when the template does not say how their attack is worked out
    # (creature_weapon_attacks)
    def creature_weapon_choices(creature)
      game_table = creature.game_table
      return [] if creature.new_record? || game_table.creature_weapon_attacks.blank?

      @creature_weapon_choices ||= Catalogs::CreatureWeapons.offered(game_table).pluck(:name, :key)
    end

    # A reach or a range in the numbers of the language (« 1,5 » in French), as FieldTypes::Attacks reads it back
    def attack_distance_value(distance)
      return distance unless distance.is_a?(Numeric)

      number_with_precision(distance, precision: 2, strip_insignificant_zeros: true)
    end

    # The group of attacks adds and removes its lines; in a block of with_help_bubbles, its help opens in a bubble
    def attacks_block_data(hint)
      bubble = sheet_help_bubble_block_data(hint)
      { controller: ["repeated-lines", bubble[:controller]].compact.join(" "), action: bubble[:action] }.compact
    end
  end
end
