# What the people of a table see of its changes without reloading their page (Anthony's reports of 30 November):
# a table deleted sends everyone away; its name, its cover or its rules changed show on "My tables" and in the game
# room; a table finished shows its invitations to the invited players (PersonalStream, GameTableChannel)
module TableBroadcasts
  extend ActiveSupport::Concern

  # What its card and its top show on "My tables"
  FACE_COLUMNS = %w[name description cover_image sheet_template_id].freeze
  # What the game room reads besides its face: the rules, the catalogue
  ROOM_COLUMNS = (FACE_COLUMNS + %w[
    rules starting_level players_choose_level limit_skill_choices origin_feats level_feats ability_scores_typed
    ability_rerolls multiclassing encumbrance encounter_from_board disabled_catalog_keys template_snapshot
  ]).freeze

  included do
    before_destroy :remember_people, prepend: true
    after_destroy_commit :send_people_away
    after_update_commit :refresh_game_rooms, if: -> { saved_changes.keys.intersect?(ROOM_COLUMNS) }
    after_update_commit :tell_people_of_the_change, if: -> { saved_changes.keys.intersect?(FACE_COLUMNS) }
    after_update_commit :show_invitations, if: -> { saved_change_to_status? && !draft? }
  end

  private

  def remember_people
    @people = participations.includes(:user).map(&:user)
  end

  def send_people_away
    @people.each { |person| PersonalStream.table_left(person, self) }
  end

  def refresh_game_rooms
    Turbo::StreamsChannel.broadcast_refresh_to(self)
  end

  # The players and the invited ones: their cards
  def tell_people_of_the_change
    participations.includes(:user).each { |participation| PersonalStream.table_changed(participation.user, self) }
  end

  # The invitations by username wait for a ready table: on the bell and "My tables" of the invited players now
  def show_invitations
    participations.pending.includes(:user).each do |participation|
      NotificationsBell.ring(participation.user)
      PersonalStream.table_changed(participation.user, self)
    end
  end
end
