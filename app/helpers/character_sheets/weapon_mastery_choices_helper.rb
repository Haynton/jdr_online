# The cards to tick or to pick beside the fields of a step (the fighting style and the weapon masteries, the feats, the
# choices of a class, the spellbook of a level up): the shape of a card of the creation (decision, prototype "Création
# façon jeu"), a border all around and corners of 10 px; picked, a thin border chosen-line and the tonal gold
# background, no shadow; relative, so that its hidden box (sr-only) stays in it. The secondary texts (muted, brass)
# turn to the only colours allowed on primary-soft
module CharacterSheets
  module WeaponMasteryChoicesHelper
    SCOPE = "game_tables.character_steps.weapon_mastery_choices".freeze
    CARD_CLASSES = %w[
      group/pick relative flex cursor-pointer gap-3 rounded-[10px] border border-line px-4 py-3 transition-colors
      hover:border-field-line hover:bg-surface has-checked:border-chosen-line has-checked:bg-primary-soft
      has-checked:[&_.text-muted]:text-ink has-checked:[&_.text-brass]:text-primary-soft-ink
      has-focus-visible:outline-2 has-focus-visible:outline-offset-2 has-focus-visible:outline-focus-ring
      has-disabled:cursor-not-allowed has-disabled:opacity-45 has-disabled:hover:border-line
      has-disabled:hover:bg-transparent
    ].join(" ").freeze

    # The diamond of a card whose box is hidden in it (the weapon masteries), as on the lines of the skills
    MARKER_CLASSES = %w[
      mt-1.5 size-2.5 shrink-0 rotate-45 rounded-[2px] border border-brass group-has-checked/pick:bg-brass
    ].join(" ").freeze

    # A title of the step in small capitals, as the saving throws and the skills
    TITLE_CLASSES = "float-left w-full text-xs font-bold tracking-widest text-muted uppercase".freeze

    # A kind of weapon to tick, small, under the property it gives (its box hidden in it, a diamond in its place)
    CHIP_CLASSES = %w[
      group/pick relative inline-flex h-8 cursor-pointer items-center gap-2 rounded-[10px] border border-line px-2.5
      text-sm text-ink transition-colors hover:border-field-line hover:bg-surface has-checked:border-chosen-line
      has-checked:bg-primary-soft has-checked:text-primary-soft-ink has-focus-visible:outline-2
      has-focus-visible:outline-offset-2 has-focus-visible:outline-focus-ring has-disabled:cursor-not-allowed
      has-disabled:opacity-45 has-disabled:hover:border-line has-disabled:hover:bg-transparent
    ].join(" ").freeze

    # A kind of weapon on the line of its property: lower and smaller, eight of them hold on one line
    MASTERY_CHIP_CLASSES = CHIP_CLASSES.sub("h-8 ", "h-7 ").sub("text-sm ", "text-[13px] ").freeze

    # The styles on one line from a wide screen, no more columns than styles (decision: four styles in five columns
    # stood off the middle)
    STYLE_COLUMNS = {
      1 => "lg:grid-cols-[13.5rem]", 2 => "lg:grid-cols-[repeat(2,13.5rem)]", 3 => "lg:grid-cols-[repeat(3,13.5rem)]",
      4 => "lg:grid-cols-[repeat(4,13.5rem)]", 5 => "lg:grid-cols-[repeat(4,13.5rem)] xl:grid-cols-[repeat(5,13.5rem)]"
    }.freeze

    # Under other sections, a margin; on its own step, brought up to the title of the page; in the window of the game
    # room, none: the window keeps its own under its title bar (decision of 1 December: it touched its line)
    def weapon_choices_margin_classes(after_sections:, in_game:)
      return "mt-12" if after_sections
      return "" if in_game

      "-mt-4"
    end

    def weapon_style_tiles_classes(styles)
      columns = STYLE_COLUMNS.fetch(styles.size.clamp(1, 5))
      "clear-left grid grid-cols-1 justify-center gap-1.5 pt-3 sm:grid-cols-2 #{columns}"
    end

    # The title of a group of the step of the weapons, centered in gold capitals, as the class choices
    GROUP_TITLE_CLASSES = "float-left w-full text-center text-xs font-bold tracking-widest text-brass uppercase".freeze

    # A property of mastery: its name in gold, then the kinds of weapons that give it (decision of 28 November: one
    # line each, its rule read in the box under them)
    MASTERY_LINE_CLASSES = %w[
      grid grid-cols-1 items-center gap-x-4 gap-y-1 rounded-lg px-2 py-0.5 transition-colors hover:bg-surface
      sm:grid-cols-[9rem_minmax(0,1fr)]
    ].join(" ").freeze

    def weapon_mastery_card_classes
      CARD_CLASSES
    end

    # The kinds of weapons by the property they give, its rule said once (decision: on each card, the eight rules
    # repeated made a list of thirty cards): [[property, rule, kinds]], in the order of the properties
    def weapon_kinds_by_mastery(kinds)
      kinds.group_by { |kind| [kind.mastery, kind.rule] }
           .sort_by { |(mastery, _rule), _kinds| I18n.transliterate(mastery.to_s).downcase }
           .map { |(mastery, rule), grouped| [mastery, rule, grouped] }
    end

    # What the box under the choices reads when the page opens: the style picked, else the property of the first kind
    # picked, else the first style, else the first property
    def weapon_choice_read_key(character, styles, groups)
      picked_style = styles.find { |style| style.key == character.fighting_style }
      return "style-#{picked_style.key}" if picked_style

      picked_keys = character.weapon_masteries.to_a
      picked_group = groups.index { |_mastery, _rule, kinds| kinds.any? { |kind| picked_keys.include?(kind.key) } }
      return "mastery-#{picked_group}" if picked_group
      return "style-#{styles.first.key}" if styles.any?

      "mastery-0"
    end
  end
end
