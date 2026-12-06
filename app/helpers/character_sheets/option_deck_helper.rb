# A list with icons drawn as tall cards of a deck (cards: "tall": the class, the background, the species;
# character_sheets/sections/_option_deck,
# decision of 28 November, prototype « Art déco 4 »): the cards, their rune, name and tagline, « Voir la fiche » under
# each, and what the window shows of the option
module CharacterSheets
  module OptionDeckHelper
    # The cards in rows of the same length, centred, six at most (decision of 28 November: 12 classes in two rows of
    # six, 9 species in five and four, 4 backgrounds in one row; a grid of six columns left 9 species as six and three,
    # on the left); a row wraps on a narrow screen. The height of a card follows the height of the screen (two rows of
    # cards, the title, the band of the hero and the bar of the buttons hold in it down to 1280 × 720), its width its
    # height
    MAX_CARDS_PER_ROW = 6
    DECK_CLASSES = "flex flex-col items-center gap-3".freeze
    DECK_ROW_CLASSES = "flex flex-wrap justify-center gap-3 sm:gap-x-5 lg:gap-x-7".freeze
    CARD_CLASSES = %w[
      group/deck relative block aspect-[2/3] h-[clamp(8rem,calc((100dvh-30rem)/2),15.5rem)] cursor-pointer
      [container-type:size] rounded-sm has-focus-visible:outline-2 has-focus-visible:outline-offset-4
      has-focus-visible:outline-focus-ring
    ].join(" ").freeze
    EMBLEM_CLASSES = "absolute top-[38%] left-1/2 aspect-square w-[46cqw] -translate-1/2 text-brass".freeze
    NAME_CLASSES = %w[
      absolute inset-x-[8%] top-[67%] text-center text-[clamp(9px,8.4cqw,14px)] font-extrabold tracking-[0.12em]
      whitespace-nowrap text-ink uppercase
    ].join(" ").freeze
    TAGLINE_CLASSES = %w[
      absolute inset-x-[12%] top-[76%] text-center text-[clamp(8px,6.4cqw,11px)] leading-tight text-muted
      group-has-checked/deck:text-primary-soft-ink
    ].join(" ").freeze
    # « Voir la fiche »: shown with JavaScript only (scripted), the native details under the card without it
    SEE_CLASSES = %w[
      hidden h-6 cursor-pointer items-center gap-1.5 rounded-md px-1.5 text-xs font-semibold text-link
      underline-offset-3 hover:underline scripted:inline-flex
    ].join(" ").freeze

    # The list that depends on the deck (the subclass): a quiet pill on the surface, a thin gold line around it, its
    # chevron inside, of one width whatever the option (decision of 28 November: an underlined word looked like a
    # field left empty, the toned gold shone too much, a width that followed the text moved the line)
    # 208 px on a phone: at 288 px, with its name beside it, the line went past the edge of the screen
    FOLLOWING_SELECT_CLASSES = %w[
      h-9 w-52 max-w-full cursor-pointer appearance-none truncate rounded-full border border-brass/40 bg-surface py-1
      pr-9 pl-4 text-sm font-semibold text-ink hover:border-chosen-line focus:outline-none focus-visible:outline-2
      focus-visible:outline-offset-2 focus-visible:outline-focus-ring aria-invalid:border-error-ink
      aria-invalid:bg-error-bg sm:w-72
    ].join(" ").freeze

    # A number on the ornate line (the level the players choose, decision of 28 November: in a box of its own under the
    # line it went past the screen), the pill of the list with its "−" and "+"
    FOLLOWING_NUMBER_CLASSES = %w[
      inline-flex h-9 items-center rounded-full border border-brass/40 bg-surface px-1 has-aria-invalid:border-error-ink
      has-aria-invalid:bg-error-bg [&_input]:h-8 [&_input]:w-10 [&_input]:border-0 [&_input]:bg-transparent
      [&_button]:size-7 [&_button]:rounded-full
    ].join(" ").freeze

    # The fields under the deck: [lists, numbers] on their ornate line, the others as on any page
    def option_deck_following(fields)
      lists, others = fields.partition { |field| FieldTypes.of(field).list_choices(field) }
      numbers, rest = others.partition do |field|
        type = FieldTypes.of(field)
        type.flow_group(field) == :boxes && type.stored?
      end
      [lists, numbers, rest]
    end

    # The options in rows as even as can be: 12 in [6, 6], 9 in [5, 4], 4 in [4]
    def option_deck_rows(choices)
      return [] if choices.empty?

      rows = (choices.size.to_f / MAX_CARDS_PER_ROW).ceil
      choices.each_slice((choices.size.to_f / rows).ceil).to_a
    end

    def option_deck_icon(field, option)
      partial = OptionIcons.partial(field.dig("icons", option))
      partial && render(partial, css_class: "size-full")
    end

    # The rows of the two columns of the features in the window: half of those shown (read from top to bottom)
    def option_deck_feature_rows(character, field, features)
      shown = features.count { |feature| !feature_hidden?(character, field, feature) }
      [(shown / 2.0).ceil, 1].max
    end
  end
end
