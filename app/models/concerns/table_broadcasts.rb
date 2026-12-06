# What the people of a table see of its changes without reloading their page (Anthony's reports of 30 November):
# a table deleted sends everyone away; its name, its cover or its rules changed show on "My tables" and in the game
# room; a table finished shows its invitations to the invited players (PersonalStream, GameTableChannel)
module TableBroadcasts
  extend ActiveSupport::Concern

  # What its card and its top show on "My tables"
  FACE_COLUMNS = %w[name description cover_image sheet_template_id].freeze
  # The panels of the game master that list the catalogue of the table, loaded once opened
  CATALOG_PANELS = %w[items reference].freeze
  # The rules played in the room (the experience, the weight carried), often changed from its window of settings
  PLAYED_RULE_COLUMNS = %w[rules encumbrance].freeze

  included do
    before_destroy :remember_people, prepend: true
    after_destroy_commit :send_people_away
    after_update_commit :show_the_new_name, if: :saved_change_to_name?
    after_update_commit -> { reload_room_panels(CATALOG_PANELS) }, if: :saved_change_to_disabled_catalog_keys?
    after_update_commit :show_the_rules_in_play, if: -> { saved_changes.keys.intersect?(PLAYED_RULE_COLUMNS) }
    after_update_commit -> { reload_room_panels(%w[encounter]) }, if: :saved_change_to_encounter_from_board?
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

  # Its template never changes once the table is made (SheetTemplateChoice, a draft only), its description and its
  # cover show only on "My tables": the rooms never reload for its face
  def show_the_new_name
    TableFaceSender.new(self).show_the_name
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

  # Panels of the game master loaded once opened (« Rencontre » and the enemies of the board, « Objets » and the
  # catalogue): loaded again, the rest of the room left as it is
  def reload_room_panels(panels)
    in_its_language do
      streams = panels.map do |panel|
        ApplicationController.render(partial: "game_rooms/panel_reloaded", formats: [:turbo_stream],
                                     locals: { game_table: self, panel: })
      end
      Turbo::StreamsChannel.broadcast_stream_to(self, GameTableChannel::GAME_MASTER_AUDIENCE, content: streams.join)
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
