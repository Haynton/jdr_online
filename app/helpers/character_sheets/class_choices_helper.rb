# The groups of choices of a class (CharacterSheets::ClassChoices) on the step of the skills, the window of a level
# gained and of the game room
module CharacterSheets
  module CharacterSheets::ClassChoicesHelper
    # The tiles of a group, of one width, as many by line as the group allows (container queries: the step, a window)
    # and no more than its options (decision: two prey options beside a reading pushed to the far right left a hole)
    # Four columns from 1024 px of section (decision of 29 November: from 1280 px, the step of 1216 px at 1440 px
    # kept three, and the 19 invocations of a warlock of level 5 went past the screen)
    TILES_COLUMNS = {
      1 => "@md:grid-cols-[13.5rem]",
      2 => "@md:grid-cols-[repeat(2,13.5rem)]",
      3 => "@md:grid-cols-[repeat(2,13.5rem)] @2xl:grid-cols-[repeat(3,13.5rem)]",
      4 => "@md:grid-cols-[repeat(2,13.5rem)] @2xl:grid-cols-[repeat(3,13.5rem)] @5xl:grid-cols-[repeat(4,13.5rem)]"
    }.freeze
    # The option read, under the tiles, of their width (contain: its long text does not widen the group, the tiles
    # give it its width)
    READING_CLASSES = "grid w-full rounded-xl border border-line bg-surface px-5 py-3.5 [contain:inline-size]".freeze
    # A tile: a border, the toned gold once picked, as the cards of the creation
    TILE_CLASSES = %w[
      group/tile flex min-h-11 cursor-pointer items-center gap-2.5 rounded-[10px] border border-line bg-surface px-3
      py-2 text-left transition-colors hover:border-field-line has-checked:border-chosen-line
      has-checked:bg-primary-soft has-focus-visible:outline-2 has-focus-visible:outline-offset-2
      has-focus-visible:outline-focus-ring has-disabled:cursor-not-allowed has-disabled:opacity-45
      has-disabled:hover:border-line
    ].join(" ").freeze
    # Its diamond, hollow, filled with gold once picked (the legend of the spells: to pick, picked)
    DIAMOND_CLASSES = %w[
      size-2.5 shrink-0 rotate-45 rounded-[2px] border-[1.5px] border-brass group-has-checked/tile:bg-brass
    ].join(" ").freeze
    NAME_CLASSES = %w[
      block text-[13px] leading-tight font-semibold text-ink group-has-checked/tile:text-primary-soft-ink
    ].join(" ").freeze

    def class_choice_tiles_classes(group)
      "grid grid-cols-1 gap-1.5 #{TILES_COLUMNS.fetch(group.options.size.clamp(1, 4))}"
    end

    # The option read beside the tiles when the page opens: the first picked, else the first
    def class_choice_read_option(group, picked)
      group.options.find { |option| picked.include?(option.key) } || group.options.first
    end

    # What an option needs beside its summary: « Niveau 5 · Demande Pacte de la lame », nil when nothing
    def class_choice_requirements(group, option)
      parts = []
      parts << t("game_tables.character_steps.class_choices.min_level", level: option.min_level) if option.min_level > 1
      required = option.requires && group.options.find { |candidate| candidate.key == option.requires }
      parts << t("game_tables.character_steps.class_choices.requires", option: required.label) if required
      parts.join(" · ").presence
    end
  end
end
