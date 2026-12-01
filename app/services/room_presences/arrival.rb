module RoomPresences
  # Someone's room has opened, or says it is still open (GameTableChannel, every few seconds): they are seen now; when
  # they were not in the room, the chat says they came in and their dot lights up (a room opened again within
  # Departures::GRACE says nothing). Who has left meanwhile has their dot turned off first; the beat shared by the
  # servers first of all, so that an outage of all of them is known before anyone counts as gone (CableHeartbeat)
  class Arrival
    def initialize(participation, now: Time.current)
      @participation = participation
      @now = now
    end

    def call
      CableHeartbeat.beat(@now)
      Departures.new(@participation.game_table, now: @now).call
      @participation.with_lock do
        came_in = !@participation.in_room?
        @participation.update!(in_room: true, room_seen_at: @now)
        next unless came_in

        RoomPresences.record_arrival(@participation)
        RoomPresences.show(@participation)
      end
    end
  end
end
