module RoomPresences
  # Who has left the game room of a table: their room has not said it was open for GRACE (a refresh of the page, a
  # short cut of the network come back sooner and say nothing). Their dot goes off (RoomPresences.show), and the music
  # stops when the game master is the one gone (JukeboxPlayer); nothing is written in the chat. Looked for every few
  # seconds by the rooms still open (GameTableChannel), and when someone comes in (Arrival). Right after an outage of
  # all the servers (CableHeartbeat: a deployment, the daily restart of Heroku), everyone was cut at once: nobody counts
  # as gone before GRACE has passed since it ended, the rooms that come back within it say nothing (Julien's review of
  # 1 December)
  class Departures
    GRACE = 15.seconds

    def initialize(game_table, now: Time.current)
      @game_table = game_table
      @now = now
    end

    def call
      return if just_after_an_outage?

      gone = @game_table.participations.where(in_room: true).where(room_seen_at: ...(@now - GRACE))
      gone.find_each { |participation| announce_departure(participation) }
    end

    private

    def just_after_an_outage?
      outage_ended_at = CableHeartbeat.outage_ended_at
      outage_ended_at.present? && outage_ended_at > @now - GRACE
    end

    # Checked again under the lock: two rooms may look at the same time, only one writes it. The music of a game
    # master who has left stops with them, once their lock is let go
    def announce_departure(participation)
      departed = participation.with_lock do
        next false unless participation.in_room? && participation.room_seen_at < @now - GRACE

        participation.update!(in_room: false)
        RoomPresences.show(participation)
        true
      end
      stop_the_music if departed && participation.game_master?
    end

    def stop_the_music
      return unless @game_table.reload.jukebox_state["source"]

      JukeboxPlayer.new(@game_table, now: @now).call("stop")
    end
  end
end
