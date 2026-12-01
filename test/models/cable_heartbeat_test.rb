require "test_helper"

# The beat shared by the servers: one line, written at most every 5 seconds, which tells an outage of all of them
class CableHeartbeatTest < ActiveSupport::TestCase
  setup do
    @start = Time.zone.local(2026, 12, 1, 20, 0, 0)
  end

  test "the first beat makes the line, with no outage before it" do
    CableHeartbeat.beat(@start)
    CableHeartbeat.beat(@start)

    assert_equal [1, @start, nil], [CableHeartbeat.count, CableHeartbeat.pick(:beat_at), CableHeartbeat.outage_ended_at]
  end

  test "a beat is written at most every 5 seconds" do
    CableHeartbeat.beat(@start)
    CableHeartbeat.beat(@start + 3.seconds)
    assert_equal @start, CableHeartbeat.pick(:beat_at)

    CableHeartbeat.beat(@start + 6.seconds)
    assert_equal @start + 6.seconds, CableHeartbeat.pick(:beat_at)
    assert_nil CableHeartbeat.outage_ended_at
  end

  test "a beat 15 seconds or more after the last one ends an outage" do
    CableHeartbeat.beat(@start)
    CableHeartbeat.beat(@start + 40.seconds)

    assert_equal @start + 40.seconds, CableHeartbeat.outage_ended_at
  end
end
