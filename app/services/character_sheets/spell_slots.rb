# The spell slots of a character, as the template declares them (character_fields.spell_slots; spent in the game room
# since 26 November, CharacterSpellSlots): the table count_from of the class (heroic fantasy: slots), its
# list at the level of the character, a number per level of spell from level 1. The label and the help are the
# template's, or the class's own when it gives them (label_from, help_from: the pact slots of heroic fantasy, all of
# one level, regained after a short rest): no rule of a game is written here.
# With multiclassing (decision of 28 November, SRD 5.2.1), the slots come in pools: the classes whose multiclass effect
# counts their levels (caster_level_divisor: all of them, or half rounded up) share one, read in the multiclass_table
# of the template at the total of those levels as soon as two of them cast spells; a class that does not count them
# (the warlock) keeps its own slots, at its own level, in a pool of its own (its spent slots under "Occultiste:3")
module CharacterSheets
  class CharacterSheets::SpellSlots
    # The label and help to show, [level of spell, count] for each level with slots, what is spent by level of spell
    # ({ 1 => 2 }), whether they come back after a short rest (recovery_from: the pact slots), and the key of the pool
    # (nil for the first one, the name of its class for a pool of its own beside it)
    Slots = Data.define(:label, :help, :counts, :used, :short_rest, :pool) do
      def total(spell_level)
        counts.to_h.fetch(spell_level, 0)
      end

      def used_at(spell_level)
        used.fetch(spell_level, 0)
      end

      # The key its spent slots are kept under in spell_slots_used
      def used_key(spell_level)
        pool ? "#{pool}:#{spell_level}" : spell_level.to_s
      end

      # The end of the id of its section in the page
      def dom_key
        pool ? "-#{pool.parameterize}" : ""
      end
    end

    def initialize(character)
      @character = character
      @declared = character.game_table.spell_slots
    end

    # The first pool, nil for a template without slots, or a class with none at this level
    def call
      pools.first
    end

    # Every pool of slots, the shared one first: [] without slots
    def pools
      return [] if @declared.blank?

      @pools ||= pool_sources.each_with_index.filter_map do |(counts, choices, shared), position|
        build_slots(counts, choices, shared:, pool: (choices.class_option if position.positive?))
      end
    end

    # The pool a key of spell_slots_used names (nil: the first one), nil when the character has none such
    def find(pool)
      pools.find { |slots| slots.pool == pool.presence }
    end

    private

    # [counts, its class, shared] for each pool: the multiclass table once two classes that count their levels cast
    # spells, each other class its own table at its own level
    def pool_sources
      casting = @character.spell_choices_by_class
      counted, apart = casting.partition { |choices| divisor_of(choices) }
      return casting.map { |choices| [own_counts(choices), choices, false] } if counted.size < 2

      [[shared_counts(counted), counted.first, true]] + apart.map { |choices| [own_counts(choices), choices, false] }
    end

    # How its levels count toward the shared slots (ChoiceEffects::Multiclass: caster_level_divisor), nil when it keeps
    # its own slots apart
    def divisor_of(choices)
      effects = @character.class_levels.effects_of(choices.class_option).to_h
      effects.dig(ChoiceEffects::Multiclass::KEY, "caster_level_divisor")
    end

    # The slots of the multiclass table at the total of the caster levels of the classes that share them
    def shared_counts(counted)
      caster_level = counted.sum { |choices| (choices.class_level.to_f / divisor_of(choices)).ceil }
      counts_of(@declared["multiclass_table"].to_a[caster_level.clamp(1, 20) - 1])
    end

    def own_counts(choices)
      table = choices.spellcasting[@declared["count_from"]]
      table.is_a?(Array) ? counts_of(table[choices.class_level - 1]) : []
    end

    def counts_of(row)
      row.to_a.each.with_index(1).filter_map do |count, spell_level|
        [spell_level, count] if count.to_i.positive?
      end
    end

    # A pool of one class reads its own label, help and recovery (the pact slots); the shared pool the template's
    def build_slots(counts, choices, shared:, pool:)
      return if counts.empty?

      own = ->(setting) { class_value(choices.spellcasting, setting) unless shared }
      Slots.new(label: own.call("label_from") || @declared["label"], help: own.call("help_from") || @declared["help"],
                counts: counts, used: used_by_level(counts, pool),
                short_rest: own.call("recovery_from") == "short_rest", pool: pool)
    end

    # What is spent, never more than the slots of that level (a level lost, a class changed)
    def used_by_level(counts, pool)
      spent = @character.spell_slots_used.to_h
      counts.to_h do |spell_level, count|
        key = pool ? "#{pool}:#{spell_level}" : spell_level.to_s
        [spell_level, spent[key].to_i.clamp(0, count)]
      end
    end

    def class_value(spellcasting, setting)
      spellcasting[@declared[setting]].presence if @declared[setting]
    end
  end
end
