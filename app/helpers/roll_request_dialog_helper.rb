# The window where the game master asks a roll (game_rooms/_roll_request_dialog): the players to ask, the fields of
# the sheet, the numbers and who reads the results
module RollRequestDialogHelper
  DIALOG_ID = "game-room-roll-request-dialog".freeze
  LEGEND_CLASSES = "mb-0.5 text-xs font-semibold tracking-wider text-muted uppercase".freeze
  # A player to ask, or « Toute la table »: a check box in a pill of its own, gold once chosen like the pills
  CHIP_CLASSES = %w[
    inline-flex h-8 cursor-pointer items-center gap-1.5 rounded-full border border-line px-3 text-[13px] font-medium
    whitespace-nowrap text-ink transition-colors not-has-checked:hover:bg-surface-raised
    has-checked:border-brass has-checked:bg-primary-soft has-checked:font-semibold has-checked:text-primary-soft-ink
    has-focus-visible:outline-2 has-focus-visible:outline-offset-2 has-focus-visible:outline-focus-ring
  ].join(" ").freeze
  # A field of the sheet to roll, a tile with a diamond before it, filled in gold once chosen (the mastered skill of the
  # summary), the outline gold like the choices of the creation of a table; hovered, only its outline darkens (a fill
  # read as chosen). Its label on two lines rather than cut (Anthony's request: « Sauvegarde de Co… »), in the words
  # of the template
  FIELD_CHOICE_CLASSES = %w[
    flex min-h-10 min-w-0 cursor-pointer items-center gap-2.5 rounded-lg border border-line px-2.5 py-1
    text-[13px] leading-tight text-ink transition-colors not-has-checked:hover:border-field-line
    has-checked:border-brass has-checked:bg-primary-soft has-checked:font-semibold has-checked:text-primary-soft-ink
    has-focus-visible:outline-2 has-focus-visible:outline-offset-2 has-focus-visible:outline-focus-ring
  ].join(" ").freeze
  FIELD_CHOICES_GRID_CLASSES = "grid grid-cols-2 gap-1.5 sm:grid-cols-3".freeze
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

  def roll_request_chip_classes
    CHIP_CLASSES
  end

  def roll_request_field_choice_classes
    FIELD_CHOICE_CLASSES
  end

  def roll_request_field_choices_grid_classes
    FIELD_CHOICES_GRID_CLASSES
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
