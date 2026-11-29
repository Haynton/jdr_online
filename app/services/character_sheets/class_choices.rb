# What a character may pick in the groups of choices its options give (decision of 27 November, SRD 5.2.1: the
# invocations of the warlock, the metamagic of the sorcerer, the prey and tactics of the hunter, the land of the circle
# of the land): for each group the options it picked give (ChoiceEffects::ClassChoices, the class and the subclass
# added together), how many at its level, which options it may take (their level, the option they require), and what
# it picked. The groups are declared once by the template (character_fields.class_choices): no rule of a game here.
# With multiclassing, each class counts at its own level (CharacterSheets::ClassLevels), and the options of a group
# are offered up to the level of the class that gives it
module CharacterSheets
  class ClassChoices
    Option = Data.define(:key, :label, :description, :min_level, :requires, :effects)
    Group = Data.define(:key, :label, :help, :changes, :allowed_count, :options, :picked) do
      def offered_keys
        options.map(&:key)
      end

      def picked_options
        picked.filter_map { |key| options.find { |option| option.key == key } }
      end
    end

    def initialize(character, level: nil)
      @character = character
      @level = level || character.spell_choices.level
    end

    # The groups with something to pick at its level, in the order of the template
    def groups
      @groups ||= declared_groups.filter_map do |declared|
        count, level = counts_by_group[declared["key"]]
        group(declared, count, level) if count.to_i.positive?
      end
    end

    def offered?
      groups.any?
    end

    # The effects of the options picked (the spells a land always prepares), [label, effects] as the options of a list
    def picked_effects
      groups.flat_map(&:picked_options).filter_map { |option| [option.label, option.effects] if option.effects.any? }
    end

    private

    def group(declared, count, level)
      picked = Array(@character.class_choices.to_h[declared["key"]])
      options = Array(declared["options"]).map { |option| option_of(option) }
      Group.new(key: declared["key"], label: declared["label"], help: declared["help"], changes: declared["changes"],
                allowed_count: count, options: options.select { |option| available?(option, picked, level) },
                picked: picked)
    end

    def option_of(option)
      Option.new(key: option["key"], label: option["label"], description: option["description"],
                 min_level: option["min_level"].to_i, requires: option["requires"], effects: option["effects"].to_h)
    end

    # Its level reached (the level of the class that gives the group), and the option it requires picked
    def available?(option, picked, level)
      option.min_level <= level && (option.requires.nil? || picked.include?(option.requires))
    end

    def declared_groups
      @character.game_table.class_choices
    end

    # { group => [count, level] }: the counts of every option picked at the level it is read at, added together by
    # group (the class and its subclass), with the highest level of the classes that give it
    def counts_by_group
      @counts_by_group ||= option_levels.each_with_object({}) do |(effects, level), counts|
        effects.to_h[ChoiceEffects::ClassChoices::KEY].to_h.each do |key, by_level|
          count, reached = counts.fetch(key, [0, 0])
          counts[key] = [count + by_level.to_a[level - 1].to_i, [reached, level].max]
        end
      end
    end

    # [effects, level]: every option at the level asked, or, multiclassed, each class at its own level
    def option_levels
      class_levels = @character.class_levels
      return picked_option_effects.map { |effects| [effects, @level] } unless class_levels.multiclassed?

      class_levels.option_levels
    end

    def picked_option_effects
      @character.sheet_fields.filter_map do |field|
        field.dig("effects", @character.sheet[field["key"]].to_s) if field["effects"].is_a?(Hash)
      end
    end
  end
end
