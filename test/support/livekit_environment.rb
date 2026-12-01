# The three variables of a LiveKit server, set for one test and given back after it: the tests never reach LiveKit,
# they only check what our server gives to the page (VideoCalls::Server)
module LivekitEnvironment
  TEST_SERVER = {
    "LIVEKIT_URL" => "wss://fumble-quest-test.livekit.cloud",
    "LIVEKIT_API_KEY" => "APItestkey",
    "LIVEKIT_API_SECRET" => "a-test-secret-long-enough-for-hs256-signatures"
  }.freeze

  def with_livekit_server
    previous_values = TEST_SERVER.keys.index_with { |name| ENV.fetch(name, nil) }
    TEST_SERVER.each { |name, value| ENV[name] = value }
    yield
  ensure
    previous_values.each { |name, value| ENV[name] = value }
  end

  def without_livekit_server
    previous_values = TEST_SERVER.keys.index_with { |name| ENV.fetch(name, nil) }
    TEST_SERVER.each_key { |name| ENV.delete(name) }
    yield
  ensure
    previous_values.each { |name, value| ENV[name] = value }
  end
end
