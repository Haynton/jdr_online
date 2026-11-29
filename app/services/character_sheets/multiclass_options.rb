# The classes a player's character may take its next level in (decision of 28 November, SRD 5.2.1, multiclassing): its
# own classes always, and, when its table allows multiclassing, every other class whose prerequisites it meets, as
# well as those of each class it already has (ChoiceEffects::Multiclass: requires, a score of at least minimum in all
# its abilities, or in one of them). Each one with whether it may be taken and what it lacks
module CharacterSheets
  class MulticlassOptions
    Option = Data.define(:option, :level, :allowed, :requires) do
      def new_class?
        level.zero?
      end
    end

    def initialize(character)
      @character = character
      @class_levels = character.class_levels
    end

    # Its classes first (their level now), then the others when the table allows it
    def call
      own = @class_levels.entries.map do |entry|
        Option.new(entry.option, entry.level, true, requirement_of(entry.option))
      end
      return own unless multiclassing?

      others = class_field["options"].to_a - own.map(&:option)
      own + others.map { |option| Option.new(option, 0, meets_all?(option), requirement_of(option)) }
    end

    def allowed?(option)
      call.any? { |offered| offered.option == option && offered.allowed }
    end

    private

    def multiclassing?
      @character.game_table.multiclassing && class_field.present?
    end

    # The new class and every class it has
    def meets_all?(option)
      ([option] + @class_levels.entries.map(&:option)).all? { |candidate| meets?(requirement_of(candidate)) }
    end

    def meets?(requires)
      return true unless requires

      scores = @character.computed_sheet_values[:scores].to_h
      reached = Array(requires["abilities"]).map { |ability| scores[ability].to_i >= requires["minimum"].to_i }
      requires["any"] ? reached.any? : reached.all?
    end

    def requirement_of(option)
      class_field&.dig("effects", option, ChoiceEffects::Multiclass::KEY, "requires")
    end

    def class_field
      key = @character.game_table.multiclassing_rule&.dig("class_from")
      @class_field ||= @character.sheet_fields.find { |field| field["key"] == key }
    end
  end
end
