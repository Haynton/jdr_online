# Links a user to a game table, with their role there. The role lives here, not on the table,
# so that the game master of a table can change hands later
class Participation < ApplicationRecord
  include ParticipationBroadcasts

  belongs_to :user
  belongs_to :game_table
  # The character a player plays at this table (none for the game master)
  has_one :character, -> { pc }, dependent: :destroy, inverse_of: :participation

  enum :role, {
    game_master: "game_master",
    player: "player"
  }

  # A player invited by their username is pending until they accept: the table is not theirs yet
  # ("My tables", players counted). The creator of a table and the players who joined are accepted
  enum :status, {
    accepted: "accepted",
    pending: "pending"
  }

  # The invitations a player can answer: an invitation to a draft waits until the game master
  # has finished setting up the table (decision, same rule as the invitation link)
  scope :invitations_to_ready_tables, lambda {
    joins(:game_table).pending.where.not(game_tables: { status: GameTable::DRAFT_STATUS })
  }
  # "My tables": the tables of the user, and the invitations they have not answered yet
  scope :shown_in_my_tables, -> { joins(:game_table).accepted.or(invitations_to_ready_tables) }

  # Someone who leaves a table (removed by the game master, table or account deleted) stops hearing it, a second
  # later (reconnect_live_streams)
  RECONNECTION_DELAY = 1
  after_destroy_commit :reconnect_live_streams
  # and leaves the video call of the table, their camera and their sound cut for everyone (VideoCalls::RoomAdmin)
  after_destroy_commit :remove_from_video_call

  validates :role, presence: true
  validates :room_locale, inclusion: { in: I18n.available_locales.map(&:to_s) }, allow_nil: true
  validates :user_id, uniqueness: { scope: :game_table_id, message: :already_at_table }
  validates :game_table_id,
            uniqueness: { conditions: -> { game_master }, message: :game_master_taken },
            if: :game_master?

  # A player who joined a table still being prepared by its game master (decision of 29 November: the link works
  # during the preparation): they wait on the waiting page (GameTables::WaitingRoomsController), which opens their
  # character as soon as the table is ready; nothing to make before
  def waiting_for_table?
    player? && game_table.draft?
  end

  # A player makes their character before joining the game (decision); the game master has none to make
  def needs_character?
    player? && (character.nil? || character.draft?)
  end

  # What the server sends live to this person (the strip of the turn by turn, the window of a roll) has no page to
  # read their language from: the one of their account, or else the one their game room was last shown in (« Langue
  # du navigateur » chosen in the settings)
  def live_locale
    user.locale || room_locale || I18n.default_locale.to_s
  end

  def remember_room_locale(locale)
    update_column(:room_locale, locale.to_s) unless room_locale == locale.to_s
  end

  # The name the table knows them by in the game room (the chat, the video call; decision of 1 December): the name of
  # their character, else their username while they have none. The game master shows as « MJ »
  # (GameRoomHelper#room_name)
  def played_name
    character&.name.presence || user.username
  end

  # The character being made: the draft, or a new one starting with what the table gives (its level), not saved yet
  def character_draft
    character || build_character(game_table: game_table, kind: :pc, status: :draft,
                                 sheet: game_table.character_values_from_table)
  end

  private

  # Their browser reconnects and subscribes again to the streams of its page: GameTableChannel refuses this table now,
  # their other tables go on. A second later: the message that sends them away from the table (PersonalStream) and the
  # disconnection leave together, in no set order; when the disconnection came first, the message was lost and the
  # player stayed on the page (seen in the CI)
  def reconnect_live_streams
    removed_user = user
    Concurrent::ScheduledTask.execute(RECONNECTION_DELAY) do
      ActionCable.server.remote_connections.where(current_user: removed_user).disconnect(reconnect: true)
    end
  end

  # An invitation still pending never let anyone into the call; a table deleted closes its whole room at once
  # (VideoCallOfTable)
  def remove_from_video_call
    return if pending? || destroyed_with_its_table?

    identity = VideoCalls::AccessToken.identity_of(self)
    VideoCalls::RoomAdmin.later(game_table.video_room_token) { |room_admin| room_admin.remove(identity) }
  end
end
