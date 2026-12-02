module InvitationsHelper
  # "Invitation · from Luara", the gold line of the invitation cards, over the name of the table
  def invitation_eyebrow(game_table)
    label = tag.span(t("game_tables.invitation.label"), class: "text-brass")
    sender = t("game_tables.invitation.from", username: game_table.game_master&.username)
    safe_join([label, tag.span("· #{sender}", class: "text-muted")], " ")
  end

  # « La partie se joue en anglais. », in the language of the reader: a table plays in the language of its template
  # (decision of 2 December), and the player hears it before joining. Nothing for a table without a language
  def game_language_line(game_table)
    return unless game_table.locale.present?

    tag.p(t("invitations.game_language.#{game_table.locale}"), class: "mb-6 text-sm text-ink")
  end
end
