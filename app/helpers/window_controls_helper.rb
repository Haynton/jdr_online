# The controls of a window, a panel or a card of the room, one list for all of them (decision of Anthony, 9 December:
# every window had its own sizes; docs/prototypes/harmonie-des-fenetres.md). Every control is 32 px high, round by
# 8 px, its words at 13 px: buttons (button_classes size :window), fields, steppers (size :window), choices and
# toggles. Only the pills of people (28 px) and of proposals (24 px) are round. All on the gallery /dev/components
module WindowControlsHelper
  # The head of every window and panel: 44 px (a subtitle fits in it), the title 16 px from the edge, the cross of
  # 32 px centred, as far from the right edge as from the top (6 px)
  HEADER_CLASSES = "flex min-h-11 shrink-0 items-center justify-between gap-3 border-b border-line py-1 pr-1.5 " \
                   "pl-4".freeze
  HEADER_TITLE_CLASSES = "min-w-0 flex-1 truncate text-[15px] leading-5 font-semibold text-ink".freeze
  # In a window framed in gold (its line 7 px in), the cross takes the place of the stepped corner at the top right,
  # 6 px from the line, as it is 6 px from the edge of a plain window; round like the line minus those 6 px
  FRAMED_CLOSE_CLASSES = "absolute top-[13px] right-[13px] z-30 [--close-radius:5px]".freeze
  HEADER_SUBTITLE_CLASSES = "truncate text-xs leading-[15px] text-muted".freeze
  LEGEND_CLASSES = "mb-1.5 block text-[11px] font-semibold tracking-wider text-muted uppercase".freeze
  # A text or a number typed in a window: the field of the pages at 32 px (the wrapper :window of Simple Form)
  FIELD_CLASSES = SimpleFormFieldClasses::WINDOW_INPUT
  # A choice in a closed list, the field with the chevron of the pages (CollectionSelectInput::CHEVRON_CLASSES)
  SELECT_CLASSES = "#{FIELD_CLASSES} #{CollectionSelectInput::SELECT_CLASSES}".freeze
  # A choice among others (a radio button inside: Force, Normal...) or a toggle on its own (a check box: « Sans DD »),
  # gold tone and gold outline once chosen
  CHOICE_CLASSES = %w[
    relative flex h-8 min-w-0 cursor-pointer items-center justify-center gap-2 rounded-lg border border-line px-3
    text-center text-[13px] font-medium whitespace-nowrap text-ink transition-colors
    not-has-checked:hover:border-field-line has-checked:border-chosen-line has-checked:bg-primary-soft
    has-checked:font-semibold has-checked:text-primary-soft-ink
    has-focus-visible:outline-2 has-focus-visible:outline-offset-2 has-focus-visible:outline-focus-ring
    has-disabled:cursor-not-allowed has-disabled:opacity-50
  ].join(" ").freeze
  # A person or a creature to pick, its round of 20 px 4 px from the edge of the pill so both curves follow each other
  PERSON_CLASSES = %w[
    inline-flex h-7 cursor-pointer items-center gap-1.5 rounded-full border border-line pr-3 pl-[3px] text-xs
    font-medium whitespace-nowrap text-ink transition-colors not-has-checked:hover:bg-surface-raised
    has-checked:border-chosen-line has-checked:bg-primary-soft has-checked:font-semibold
    has-checked:text-primary-soft-ink
    has-focus-visible:outline-2 has-focus-visible:outline-offset-2 has-focus-visible:outline-focus-ring
  ].join(" ").freeze
  PERSON_ROUND_CLASSES = "flex size-5 shrink-0 items-center justify-center rounded-full bg-field text-muted".freeze
  # A shortcut that fills another control (« 16 Pip · DD des capacités »)
  PROPOSAL_CLASSES = %w[
    inline-flex h-6 cursor-pointer items-center gap-1 rounded-full border border-line px-2.5 text-[11px]
    whitespace-nowrap text-ink transition-colors hover:bg-surface-raised
    focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-focus-ring
  ].join(" ").freeze
  # Opens an option folded away (« Bonus… »): words alone, the only control of a window as wide as its words
  LINK_CLASSES = %w[
    inline-flex h-8 shrink-0 cursor-pointer items-center text-[13px] font-semibold whitespace-nowrap text-link
    hover:underline focus-visible:outline-2 focus-visible:outline-focus-ring
  ].join(" ").freeze
  # Controls side by side share the width alike while each one's words fit on a line, else one per line: never as
  # wide as their words, never their words on two lines. Alike only with the same sides (12 px and a border, as every
  # control above). A field keeps no width of its own (its size of 20 letters); a form of button_to is the child
  ROW_CLASSES = "flex flex-wrap gap-2 *:flex-[1_1_0] *:min-w-fit [&>input]:min-w-0".freeze
  # The groups of a window 16 px apart, the controls of a group 8 px apart
  GROUPS_CLASSES = "flex flex-col gap-4".freeze
  GROUP_CLASSES = "flex flex-col gap-2".freeze
end
