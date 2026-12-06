# A username or a picture of an account changed: its tables follow without reloading (Anthony's report of 30 November:
# the others kept the old one in the game room, its cameras and its strip, and on "My tables")
module AccountLookBroadcasts
  extend ActiveSupport::Concern

  included do
    after_update_commit :show_new_look_to_tables, if: :saved_change_to_username?
  end

  # Also called when the picture changes (Settings::AvatarsController): an attachment does not update the account.
  # The rooms get the parts that show the people (PartySender), the waiting page its game master; the others of each
  # table, the invitations included, reload "My tables" and the players of its settings (PersonalStream)
  def show_new_look_to_tables
    participations.includes(game_table: { participations: :user }).each do |participation|
      game_table = participation.game_table
      PartySender.new(game_table).call
      TableFaceSender.new(game_table).show_the_waiting_page if participation.game_master?
      game_table.participations.each do |other|
        PersonalStream.table_changed(other.user, game_table) unless other.user_id == id
      end
    end
  end
end
