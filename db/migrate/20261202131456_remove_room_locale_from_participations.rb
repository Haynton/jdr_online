# The language a game room was last shown in, read for what was sent live to each person (Participation#live_locale).
# A table now plays in the language of its template (decision of 2 December): everything is sent in that language
class RemoveRoomLocaleFromParticipations < ActiveRecord::Migration[8.1]
  def change
    remove_column :participations, :room_locale, :string
  end
end
