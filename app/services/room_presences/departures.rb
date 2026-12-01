module RoomPresences
  # Writes in the chat who has left the game room of a table: their room has not said it was open for GRACE (a refresh
  # of the page, a short cut of the network come back sooner and say nothing). Looked for every few seconds by the
  # rooms still open (GameTableChannel), and when someone comes in (Arrival): with nobody left in the room, the last
  # ones to leave are written then, before the newcomer
  class Departures
    GRACE = 15.seconds

    def initialize(game_table, now: Time.current)
      @game_table = game_table
      @now = now
    end

    def call
      gone = @game_table.participations.where(in_room: true).where(room_seen_at: ...(@now - GRACE))
      gone.find_each { |participation| announce_departure(participation) }
    end

    private

    # Checked again under the lock: two rooms may look at the same time, only one writes it
    def announce_departure(participation)
      participation.with_lock do
        next unless participation.in_room? && participation.room_seen_at < @now - GRACE

        participation.update!(in_room: false)
        RoomPresences.record(participation, :left_room)
      end
    end
  end
end
