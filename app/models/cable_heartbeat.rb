# The beat shared by all the servers of the site, one line (Julien's review of 1 December): any server with a game room
# open touches it every few seconds (RoomPresences::Arrival). Found older than RoomPresences::Departures::GRACE, no
# server was running meanwhile (a deployment, the daily restart of Heroku): the end of that outage is kept, and nobody
# counts as gone before everyone had GRACE to come back. One server or several, rolling restarts included: there is
# an outage only when none was running
class CableHeartbeat < ApplicationRecord
  EVERY = 5.seconds

  # One statement, whatever the number of servers: it writes only when the last beat is EVERY old, and reads the old
  # beat to tell an outage (PostgreSQL computes the new values from the line as it was)
  def self.beat(now = Time.current)
    return create_first(now) unless exists?

    where(beat_at: ...(now - EVERY)).update_all([<<~SQL.squish, now - RoomPresences::Departures::GRACE, now, now])
      outage_ended_at = CASE WHEN beat_at < ? THEN ? ELSE outage_ended_at END, beat_at = ?
    SQL
  end

  # When the last outage ended, nil when there was none since the first beat
  def self.outage_ended_at
    pick(:outage_ended_at)
  end

  # The first beat of the site: no outage before it. Two servers may come at the same time: the line stays one
  def self.create_first(now)
    transaction do
      connection.execute("LOCK TABLE cable_heartbeats IN EXCLUSIVE MODE")
      create!(beat_at: now) unless exists?
    end
  end
  private_class_method :create_first
end
