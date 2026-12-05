# The attacks of an NPC or a monster (FieldTypes::Attacks), one line each (character_sheets/fields/_attacks and
# _attack_line), added and removed in the page by repeated_lines_controller.js
module CharacterSheets
  module AttacksHelper
    # The placeholder of the position of a line added in the page (repeated_lines_controller.js replaces it)
    NEW_LINE_INDEX = "NEW_LINE".freeze
    # Where each part of an attack sits on its line: the name across on a phone, then two by two; on one line from
    # 672 px of line (name, bonus to hit, damage, range, "Remove")
    ATTACK_PART_CLASSES = { "name" => "col-span-2 @2xl:col-span-1", "to_hit" => "", "damage" => "",
                            "range" => "col-span-2 @2xl:col-span-1" }.freeze

    def attack_part_classes(part)
      ATTACK_PART_CLASSES.fetch(part)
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
