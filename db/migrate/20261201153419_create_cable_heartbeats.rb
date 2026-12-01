# The beat shared by all the servers of the site (Julien's review of 1 December): one line, touched every few seconds
# by any server running (CableHeartbeat). Found too old, no server was running (a deployment, the daily restart of
# Heroku): nobody has left the game room meanwhile, everyone has a moment to come back (RoomPresences::Departures)
class CreateCableHeartbeats < ActiveRecord::Migration[8.1]
  def change
    create_table :cable_heartbeats do |table|
      table.datetime :beat_at, null: false
      table.datetime :outage_ended_at
    end
  end
end
