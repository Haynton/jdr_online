module InvitationsHelper
  # "Invitation · from Luara", the gold line of the invitation cards, over the name of the table
  def invitation_eyebrow(game_table)
    label = tag.span(t("game_tables.invitation.label"), class: "text-brass")
    sender = t("game_tables.invitation.from", username: game_table.game_master&.username)
    safe_join([label, tag.span("· #{sender}", class: "text-muted")], " ")
  end
end
