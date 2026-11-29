# The class a SpellChoices reads its spells in, with multiclassing (decision of 28 November, SRD 5.2.1: each class
# prepares its spells as if it were the only one): its first class reads the lists of the sheet; another one
# (class_option) its own effects, those of its subclass comprised, at its own level. A copy of a spell chosen for
# another class carries the name of that class (CLASS_MARK), and each class reads only its own spells. Part of
# SpellChoices
module CharacterSheets
  module CharacterSheets::SpellChoicesByClass
    extend ActiveSupport::Concern

    # The class a spell was chosen for, on the copy of a spell of a class after the first one
    CLASS_MARK = "class".freeze

    class_methods do
      # One per class of the character that casts spells: its first one, then the others it took (none: [])
      def all_of(character)
        others = character.class_levels.other_classes.map { |entry| new(character, class_option: entry.option) }
        ([new(character)] + others).select(&:casts?)
      end
    end

    # Whether its class casts spells
    def casts?
      spellcasting.present?
    end

    # A class after the first one: its spells carry its name
    def other_class?
      @other_class.present? && @other_class != picked_options_with(ChoiceEffects::Spellcasting::KEY).first&.first
    end

    # What a copy of one of its spells carries: the name of its class, for a class after the first one
    def mark
      other_class? ? { CLASS_MARK => @other_class } : {}
    end

    # The spells of this class among those of the character: those that carry its name, or none for its first class
    def own_spells(spells)
      spells.to_a.select { |spell| spell[CLASS_MARK] == mark[CLASS_MARK] }
    end

    # The ability its spells are cast with (its DC, its attack), nil without spells
    def ability
      spellcasting["ability"]
    end

    # The copies of the spells always prepared, with the name of the class when it is not the first
    def always_prepared_copies
      always_prepared.copies.map { |copy| copy.merge(mark) }
    end

    # Its level in the class that casts its spells: the level of the character, or, multiclassed, its level in that
    # class (CharacterSheets::ClassLevels)
    def class_level
      class_levels = @character.class_levels
      class_levels.multiclassed? && class_option ? class_levels.level_of(class_option).clamp(1, 20) : level
    end

    private

    # Its other classes that cast spells (multiclassing), which keep their own spells
    def other_classes_of_character
      self.class.all_of(@character).select(&:other_class?)
    end

    # [class, its spellcasting effect]: the first one in the lists of the sheet, or the class given
    def picked_spellcasting
      @picked_spellcasting ||= if other_class?
                                 [@other_class, other_class_effects[ChoiceEffects::Spellcasting::KEY]]
                               else
                                 picked_options_with(ChoiceEffects::Spellcasting::KEY).first
                               end
    end

    # The effects of the class given, with its subclass (CharacterSheets::ClassLevels)
    def other_class_effects
      @character.class_levels.effects_of(@other_class)
    end

    def always_prepared_options
      return picked_options_with(ChoiceEffects::AlwaysPreparedSpells::KEY) unless other_class?

      value = other_class_effects[ChoiceEffects::AlwaysPreparedSpells::KEY]
      value ? [[@other_class, value]] : []
    end
  end
end
