# The language a game room was last shown in, no longer read since a table plays in the language of its template
# (decision of 2 December). Removed once the version that ignores it is online (PR #206): the version still online
# while this one starts no longer writes it
class RemoveRoomLocaleFromParticipations < ActiveRecord::Migration[8.1]
  def change
    remove_column :participations, :room_locale, :string
  end
end
