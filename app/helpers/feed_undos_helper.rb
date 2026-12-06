# « Annuler » of the game master on a line of the feed (FeedUndos). The line is the same for the whole table (sent
# once by the channel): the button is in it for everyone, shown only in the chat of the game master (data-game-master
# on game_rooms/_chat); the server refuses anyone else
module FeedUndosHelper
  # A small pill at the end of the line, like « Jet » under a player in the strip (RollRequestsHelper)
  UNDO_BUTTON_CLASSES = %w[
    flex h-6 cursor-pointer items-center gap-1 rounded-full border border-line bg-surface px-2 text-[11px]
    font-semibold whitespace-nowrap text-ink hover:bg-surface-raised
    focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-focus-ring
  ].join(" ").freeze
  # Its form shows only in the chat of the game master
  UNDO_FORM_CLASSES = "hidden shrink-0 group-data-game-master/chat:block".freeze

  def feed_undo_offered?(line)
    FeedUndos.offered?(line)
  end

  # Asked before, in the words of the line: who gets back what
  def feed_undo_question(line)
    key, values = FeedUndos.of(line).question(line)
    t(key, **values)
  end

  # « Annuler l'attaque » beside « Garder l'attaque »: in the words of the kind of line
  def feed_undo_form_options(line)
    scope = FeedUndos.of(line)::SCOPE
    { class: UNDO_FORM_CLASSES,
      data: { turbo_confirm: feed_undo_question(line), confirm_button: t("#{scope}.confirm"),
              cancel_button: t("#{scope}.keep") } }
  end
end
