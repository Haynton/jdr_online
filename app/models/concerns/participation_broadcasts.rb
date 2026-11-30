# What the others see of a participation without reloading their page (Anthony's reports of 30 November): a player
# who joins or leaves the table in the game room and on "My tables", an invitation on the bell, a removed player sent
# away from the pages of the table
module ParticipationBroadcasts
  extend ActiveSupport::Concern

  # Run before the reconnection of a removed player (Participation, defined after: callbacks run in the order they are
  # defined), so that the message leaves while they still listen
  included do
    after_commit :refresh_rooms_of_the_table, if: :changes_who_plays?
    after_commit :tell_the_invited_player, if: :invitation_changed?
    after_commit :tell_the_other_members, if: -> { changes_who_plays? || invitation_changed? }
    after_destroy_commit :send_away_from_the_table, if: :accepted?, unless: :destroyed_with_its_table?
  end

  private

  # Someone joins (link, invitation accepted) or leaves the table: the game room and the waiting page refresh
  # (cameras, strip of the fighters). Not when the whole table goes (TableBroadcasts)
  def changes_who_plays?
    return accepted? && !destroyed_with_its_table? if destroyed?
    return accepted? if previously_new_record?

    saved_change_to_status?
  end

  def refresh_rooms_of_the_table
    Turbo::StreamsChannel.broadcast_refresh_to(game_table)
  end

  # An invitation sent, answered or withdrawn changes the bell and "My tables" of the invited player (its card)
  def invitation_changed?
    pending? || saved_change_to_status?
  end

  def tell_the_invited_player
    NotificationsBell.ring(user)
    PersonalStream.table_changed(user, game_table)
  end

  # "My tables" of the others (the players of the card), the section Players of the settings of the game master
  def tell_the_other_members
    return if destroyed_with_its_table?

    game_table.participations.accepted.where.not(user_id:).includes(:user).each do |participation|
      PersonalStream.table_changed(participation.user, game_table)
    end
  end

  # Removed by the game master: their pages of the table are left, their "My tables" loses its card
  def send_away_from_the_table
    PersonalStream.table_left(user, game_table)
  end

  def destroyed_with_its_table?
    destroyed_by_association&.active_record == GameTable
  end
end
