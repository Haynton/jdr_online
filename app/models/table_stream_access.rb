# Who may hear a live stream of a game table: its game master and its accepted players; the stream of the game master
# to them alone, the stream of one participation to its owner alone. Read by GameTableChannel at each subscription and
# by the catch-up of the journal (LiveStreamMessagesController), which must refuse the same people
class TableStreamAccess
  def initialize(user)
    @user = user
  end

  # The stream name inside a signed name, if the signature is ours and the user may hear it
  def stream_name_heard(signed_stream_name)
    stream_name = Turbo.signed_stream_verifier.verified(signed_stream_name.to_s,
                                                        purpose: GameTableChannel::SIGNATURE_PURPOSE)
    stream_name if stream_name && may_listen_to?(stream_name)
  end

  # Accepted only: an invitation not answered yet does not let one in
  def participation_at(game_table)
    return unless game_table && @user

    @user.participations.accepted.find_by(game_table: game_table)
  end

  private

  # The stream name is the table (its GlobalID), then the audience: the game master, or one participation (its GlobalID)
  def may_listen_to?(stream_name)
    game_table_id, audience = stream_name.split(":", 2)
    participation = participation_at(GlobalID::Locator.locate(game_table_id, only: GameTable))
    return false unless participation

    audience.nil? || audience == participation.to_gid_param ||
      (audience == GameTableChannel::GAME_MASTER_AUDIENCE && participation.game_master?)
  end
end
