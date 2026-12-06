# The window where the game master asks a roll (game_rooms/_roll_request_dialog): the players to ask, the fields of
# the sheet, the numbers and who reads the results
module RollRequestDialogHelper
  DIALOG_ID = "game-room-roll-request-dialog".freeze
  # A <legend> is left out of the gap of its fieldset: its own margin under it
  LEGEND_CLASSES = "mb-2.5 text-xs font-semibold tracking-wider text-muted uppercase".freeze
  # The diamond on the middle of the line under the header and over the footer, art deco: hollow, gold outline
  RULE_DIAMOND_CLASSES = "pointer-events-none absolute left-1/2 z-10 size-2.5 -translate-x-1/2 rotate-45 " \
                         "rounded-[1.5px] border border-brass bg-surface".freeze
  # The round of a player in a pill (or of « Toute la table »): 24 px, 4 px from the edge of the 32 px pill, so its
  # curve follows the one of the pill
  CHIP_ROUND_CLASSES = "flex size-6 shrink-0 items-center justify-center rounded-full bg-field text-muted".freeze
  # A player to ask, or « Toute la table »: a check box in a pill of its own, gold once chosen like the pills
  CHIP_CLASSES = %w[
    inline-flex h-8 cursor-pointer items-center gap-2 rounded-full border border-line text-[13px] font-medium
    whitespace-nowrap text-ink transition-colors not-has-checked:hover:bg-surface-raised
    has-checked:border-brass has-checked:bg-primary-soft has-checked:font-semibold has-checked:text-primary-soft-ink
    has-focus-visible:outline-2 has-focus-visible:outline-offset-2 has-focus-visible:outline-focus-ring
  ].join(" ").freeze
  # Even sides for a pill of words alone (« Sans DD »); 3 px on the left for one with a round, so it sits 4 px from
  # the edge, border included
  CHIP_PADDING_CLASSES = { words: "px-3.5", round: "pr-3.5 pl-[3px]" }.freeze
  # A choice of a row of the window (what to roll, the mode, who reads the result), in tiles all in sight rather than
  # pills scrolling on their side (Anthony's request: on a phone, nothing said « Compétences » was further), chosen in
  # the art deco of our art direction: gold tone, gold outline and the gold diamond on the middle of the bottom edge
  # (game_tables/_deco_choice_marks, after its radio button, a peer)
  SEGMENT_CLASSES = %w[
    relative flex min-h-10 cursor-pointer items-center justify-center rounded-lg border border-line px-1.5 py-2
    text-center text-xs leading-tight font-medium text-balance text-ink transition-colors
    not-has-checked:hover:border-field-line has-checked:border-brass has-checked:bg-primary-soft
    has-checked:font-semibold has-checked:text-primary-soft-ink
    has-focus-visible:outline-2 has-focus-visible:outline-offset-2 has-focus-visible:outline-focus-ring
  ].join(" ").freeze
  # Four kinds of roll: two by two on a phone; in one line beyond, each as wide as its words plus a share of the rest
  # (equal columns put « Jets de sauvegarde » on two lines). Three choices: in one line, alike
  SEGMENTS_GRID_CLASSES = {
    3 => "grid grid-cols-3 gap-1.5",
    4 => "flex flex-wrap gap-1.5 *:grow *:basis-[calc(50%-0.1875rem)] sm:flex-nowrap sm:*:basis-auto"
  }.freeze
  # A field of the sheet to roll, a tile with a diamond before it, filled in gold once chosen (the mastered skill of the
  # summary), the outline gold like the choices of the creation of a table; hovered, only its outline darkens (a fill
  # read as chosen). Its label on two lines rather than cut (Anthony's request: « Sauvegarde de Co… »), in the words
  # of the template
  FIELD_CHOICE_CLASSES = %w[
    relative flex min-h-10 min-w-0 cursor-pointer items-center gap-2.5 rounded-lg border border-line bg-surface
    px-2.5 py-1
    text-[13px] leading-tight text-ink transition-colors not-has-checked:hover:border-field-line
    has-checked:border-brass has-checked:bg-primary-soft has-checked:font-semibold has-checked:text-primary-soft-ink
    has-focus-visible:outline-2 has-focus-visible:outline-offset-2 has-focus-visible:outline-focus-ring
  ].join(" ").freeze
  # The name on a field tile, on two lines rather than cut
  FIELD_NAME_CLASSES = "min-w-0 text-balance wrap-break-word".freeze
  # The fields of the kind chosen, in a well a little deeper than the window (page): read as what the tile above holds,
  # not as one more row of the same choices
  FIELD_CHOICES_GRID_CLASSES = "grid grid-cols-2 gap-1.5 rounded-xl bg-page p-2 sm:grid-cols-3".freeze
  DIAMOND_CLASSES = %w[
    size-2 shrink-0 rotate-45 rounded-[1.5px] ring-[1.5px] ring-field-line ring-inset
    peer-checked:bg-brass peer-checked:ring-0
  ].join(" ").freeze
  # Who reads the results, in the order of the window (RollRequest::RESULT_SEEN_BY)
  AUDIENCE_KEYS = {
    "table" => "game_rooms.roll_request_dialog.seen_by_choices.table",
    "roller" => "game_rooms.roll_request_dialog.seen_by_choices.roller",
    "game_master" => "game_rooms.roll_request_dialog.seen_by_choices.game_master"
  }.freeze
  AUDIENCE_HELP_KEYS = {
    "table" => "game_rooms.roll_request_dialog.seen_by_help.table",
    "roller" => "game_rooms.roll_request_dialog.seen_by_help.roller",
    "game_master" => "game_rooms.roll_request_dialog.seen_by_help.game_master"
  }.freeze

  def roll_request_legend_classes
    LEGEND_CLASSES
  end

  def roll_request_chip_classes(with_round: false)
    "#{CHIP_CLASSES} #{CHIP_PADDING_CLASSES.fetch(with_round ? :round : :words)}"
  end

  def roll_request_chip_round_classes
    CHIP_ROUND_CLASSES
  end

  def roll_request_rule_diamond_classes(edge)
    "#{RULE_DIAMOND_CLASSES} #{edge == :bottom ? '-bottom-[5.5px]' : '-top-[5.5px]'}"
  end

  def roll_request_segment_classes
    SEGMENT_CLASSES
  end

  # A grid of three choices in one line, or of more, two by two on a phone
  def roll_request_segments_grid_classes(count)
    SEGMENTS_GRID_CLASSES.fetch(count.clamp(3, 4))
  end

  def roll_request_field_choice_classes
    FIELD_CHOICE_CLASSES
  end

  def roll_request_field_choices_grid_classes
    FIELD_CHOICES_GRID_CLASSES
  end

  # The name of a field on its tile: shorter when the row above says the rest (RollRequestChoices#shown_label), its
  # whole label then for a screen reader and in a tooltip
  def roll_request_field_name(choices, field, group)
    label = field["label"]
    shown = choices.shown_label(field, group)
    return tag.span(label, class: FIELD_NAME_CLASSES) if shown == label

    tag.span(shown, class: FIELD_NAME_CLASSES, title: label, aria: { hidden: true }) + tag.span(label, class: "sr-only")
  end

  def roll_request_diamond_classes
    DIAMOND_CLASSES
  end

  # The players the game master may ask: those whose character is made (a draft has no sheet to roll from)
  def roll_request_players(game_room)
    game_room.game_table.participations.player.accepted.includes(:user, character: { avatar_attachment: :blob })
             .order(:id).select { |player| player.character&.complete? }
  end

  def roll_request_modes(game_table)
    Array(game_table.dice_rolls["modes"])
  end

  def roll_request_audiences
    AUDIENCE_KEYS.transform_values { |key| t(key) }
  end

  def roll_request_audience_help(audience)
    t(AUDIENCE_HELP_KEYS.fetch(audience))
  end
end
