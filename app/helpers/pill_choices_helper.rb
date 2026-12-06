# A choice among a few, in one pill (decision of Anthony, 2 December, first on « Langue de la partie »: the field-like
# segmented control of the theme selector did not fit our art direction): the shape of the filter pills (32 px, line
# border, 13 px), each choice a radio button or a check box hidden from sight but still focused and read, its label the
# chosen one in the gold tone of the pills and of the active link (primary-soft, 6.05 and 8.24), bold too, not by
# color alone. Used by the language of a new table and by the window where the game master asks a roll
module PillChoicesHelper
  PILL_GROUP_CLASSES = %w[
    inline-flex h-8 w-fit max-w-full items-center gap-0.5 rounded-full border border-line p-0.5
  ].join(" ").freeze
  PILL_CHOICE_CLASSES = %w[
    inline-flex h-full cursor-pointer items-center gap-1.5 rounded-full px-3 text-[13px] font-medium whitespace-nowrap
    text-ink transition-colors
    not-has-checked:hover:bg-surface-raised
    has-checked:bg-primary-soft has-checked:font-semibold has-checked:text-primary-soft-ink
    has-focus-visible:outline-2 has-focus-visible:outline-offset-2 has-focus-visible:outline-focus-ring
    has-disabled:cursor-not-allowed has-disabled:opacity-50
  ].join(" ").freeze

  def pill_group_classes
    PILL_GROUP_CLASSES
  end

  def pill_choice_classes
    PILL_CHOICE_CLASSES
  end
end
