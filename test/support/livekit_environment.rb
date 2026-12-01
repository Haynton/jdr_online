# The three variables of a LiveKit server, set for one test and given back after it: the tests never reach LiveKit,
# they only check what our server gives to the page (VideoCalls::Server) and what it would ask of LiveKit
# (VideoCalls::RoomAdmin, its requests caught by with_livekit_requests)
module LivekitEnvironment
  TEST_SERVER = {
    "LIVEKIT_URL" => "wss://fumble-quest-test.livekit.cloud",
    "LIVEKIT_API_KEY" => "APItestkey",
    "LIVEKIT_API_SECRET" => "a-test-secret-long-enough-for-hs256-signatures"
  }.freeze

  # A request to LiveKit, as our server would send it
  LivekitRequest = Struct.new(:uri, :body, :token)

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

  # Catches the requests to LiveKit in a queue (some leave from another thread) and answers them with the given HTTP
  # status, as LiveKit would
  def with_livekit_requests(status: "200")
    requests = Queue.new
    VideoCalls::RoomAdmin.sender = lambda do |uri, body, token|
      requests << LivekitRequest.new(uri, body, token)
      livekit_answer(status)
    end
    yield requests
  ensure
    VideoCalls::RoomAdmin.sender = nil
  end

  # An answer already read, as Net::HTTP gives it once the request is over
  def livekit_answer(status)
    answer = Net::HTTPResponse::CODE_TO_OBJ.fetch(status).new("1.1", status, "")
    answer.instance_variable_set(:@read, true)
    answer.instance_variable_set(:@body, "")
    answer
  end
end
