# The classes of a character and its level in each (decision of 28 November, SRD 5.2.1, multiclassing): its first
# class is the option picked in the class list (character_fields.multiclassing: class_from), the others those it took
# at a level gained (characters.multiclass_levels: { "5" => "Magicien" }), each with the subclass picked for it
# (characters.multiclass_subclasses: { "Magicien" => "Évocateur" }); a level without an entry is of its first class.
# What a class gives by level (its features, resources, choices) is read at its own level; the proficiency bonus and
# what the species and the background give, at the level of the character. A template without multiclassing, or a
# character of one class, reads every option at the level of the character, as before
module CharacterSheets
  class ClassLevels
    # A class of the character: its option, its level in it, its effects (with those of its subclass), whether it is
    # the first one
    Entry = Data.define(:option, :level, :effects, :first)

    def self.of(character)
      new(fields: character.sheet_fields, sheet: character.sheet, total_level: character.current_level,
          multiclass: { levels: character.multiclass_levels, subclasses: character.multiclass_subclasses },
          class_list_key: character.game_table.multiclassing_rule&.dig("class_from"))
    end

    # multiclass: the class taken at each level gained in another one (levels), the subclass of each (subclasses)
    def initialize(fields:, sheet:, total_level:, class_list_key:, multiclass: {})
      @fields = fields
      @sheet = sheet
      @total_level = total_level
      @multiclass_levels = multiclass[:levels].to_h.transform_keys(&:to_s)
      @multiclass_subclasses = multiclass[:subclasses].to_h
      @class_list_key = class_list_key
    end

    def first_option
      @class_list_key && @sheet[@class_list_key].presence
    end

    # The class taken at a level of the character (1 to its level)
    def class_at(level)
      @multiclass_levels[level.to_s].presence || first_option
    end

    # Its classes, its first one first, then the others in the order it took them
    def entries
      @entries ||= levels_by_class.map do |option, level|
        Entry.new(option: option, level: level, effects: effects_of(option), first: option == first_option)
      end
    end

    def multiclassed?
      entries.size > 1
    end

    def level_of(option)
      levels_by_class[option].to_i
    end

    def first_class_level
      first_option ? level_of(first_option) : @total_level
    end

    # The effects of a class: the first one with those of its subclass (the lists that depend on the class list),
    # another one its own with those of the subclass picked for it
    def effects_of(option)
      return {} unless option

      own = class_field&.dig("effects", option).to_h
      refining_fields.reduce(own) do |effects, field|
        effects.merge(field.dig("effects", subclass_of(option, field).to_s).to_h)
      end
    end

    # The option picked in a list that depends on the class list (its subclass): on the sheet for the first class, in
    # multiclass_subclasses for another one
    def subclass_of(option, field)
      option == first_option ? @sheet[field["key"]] : @multiclass_subclasses[option]
    end

    # The effects of the class taken at a level (the hit die of that level)
    def effects_at(level)
      effects_of(class_at(level))
    end

    # [effects, level] for every option the character picked that has effects: the class list and the lists that depend
    # on it at the level of the first class, the other lists at the level of the character, then the other classes at
    # their own level
    def option_levels
      picked = picked_fields.map { |field| [field.dig("effects", @sheet[field["key"]].to_s), level_for(field)] }
      picked + other_classes.map { |entry| [entry.effects, entry.level] }
    end

    # The level an option of a list is read at: the level of its first class for the class list and the lists that
    # depend on it, the level of the character for the others
    def level_for(field)
      class_related?(field) ? first_class_level : @total_level
    end

    # Its classes after the first one
    def other_classes
      entries.reject(&:first)
    end

    def class_field
      @fields.find { |field| field["key"] == @class_list_key }
    end

    # The training of its first class, then what each other class gives a character that multiclasses into it
    # (ChoiceEffects::Multiclass: training)
    def training
      others = other_classes.flat_map { |entry| Array(entry.effects.dig(ChoiceEffects::Multiclass::KEY, "training")) }
      (Array(effects_of(first_option)["training"]) + others).uniq
    end

    private

    def levels_by_class
      @levels_by_class ||= (1..@total_level).map { |level| class_at(level) }.compact.tally
    end

    def refining_fields
      @fields.select { |field| field["options_from"] == @class_list_key && field["effects"].is_a?(Hash) }
    end

    def class_related?(field)
      @class_list_key && (field["key"] == @class_list_key || field["options_from"] == @class_list_key)
    end

    def picked_fields
      @fields.select { |field| field["effects"].is_a?(Hash) && field.dig("effects", @sheet[field["key"]].to_s) }
    end
  end
end
