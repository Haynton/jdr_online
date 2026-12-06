# What the people of a table see of its changes without reloading their page (Anthony's reports of 30 November):
# a table deleted sends everyone away; its name, its cover or its rules changed show on "My tables" and in the game
# room; a table finished shows its invitations to the invited players (PersonalStream, GameTableChannel)
module TableBroadcasts
  extend ActiveSupport::Concern

  # What its card and its top show on "My tables"
  FACE_COLUMNS = %w[name description cover_image sheet_template_id].freeze
  # What the game room reads besides its face: the catalogue and the template (the rules of the creation, read by its
  # windows when they open, need nothing)
  ROOM_COLUMNS = (FACE_COLUMNS + %w[disabled_catalog_keys template_snapshot]).freeze
  # The rules played in the room (the experience, the weight carried), often changed from its window of settings
  PLAYED_RULE_COLUMNS = %w[rules encumbrance].freeze

  included do
    before_destroy :remember_people, prepend: true
    after_destroy_commit :send_people_away
    after_update_commit :refresh_game_rooms, if: -> { saved_changes.keys.intersect?(ROOM_COLUMNS) }
    after_update_commit :show_the_rules_in_play, if: -> { saved_changes.keys.intersect?(PLAYED_RULE_COLUMNS) }
    after_update_commit :reload_the_encounter_panel, if: :saved_change_to_encounter_from_board?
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

  # Each character's speed and weight carried, its points of experience in the window of the game master: the rooms
  # never reload for it
  def show_the_rules_in_play
    characters.pc.complete.includes(:participation).find_each do |character|
      CharacterValuesSender.new(character).to_the_table
      InventorySender.new(character).to_its_player
      LevelGrantSender.new(character).to_game_master
    end
  end

  # « Rencontre », loaded once opened, lists the enemies of the board or not: the game master's panel loads again
  def reload_the_encounter_panel
    in_its_language do
      streams = ApplicationController.render(partial: "game_rooms/panel_reloaded", formats: [:turbo_stream],
                                             locals: { game_table: self, panel: "encounter" })
      Turbo::StreamsChannel.broadcast_stream_to(self, GameTableChannel::GAME_MASTER_AUDIENCE, content: streams)
    end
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
