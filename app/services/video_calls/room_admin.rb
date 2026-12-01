require "net/http"

# What only our server may do in the room of a table on LiveKit, by its API (RoomService), signed like an entrance
# token but with the right to manage this one room (roomAdmin): put someone out of the call, cut the microphone of
# someone for everyone. The browser never gets this right: our server checks first who asks (the game master) or why
# (someone removed from the table). A call that fails (LiveKit out of reach, the person not in the call) is written in
# the logs and changes nothing else: the table goes on
module VideoCalls
  class RoomAdmin
    TIMEOUT = 3
    SERVICE_PATH = "/twirp/livekit.RoomService".freeze
    # A token that manages a room only lasts for the request it signs
    TOKEN_LIFETIME = 1.minute
    NETWORK_ERRORS = [Timeout::Error, SocketError, SystemCallError, IOError, OpenSSL::SSL::SSLError].freeze

    # What sends the requests to LiveKit: Net::HTTP, unless a test gives its own (the tests never reach LiveKit)
    class << self
      attr_accessor :sender
    end

    def initialize(room_name)
      @room_name = room_name
      @sender = self.class.sender || method(:send_request)
    end

    # Out of the call: their camera and their sound stop for everyone, and on LiveKit Cloud their token no longer opens
    # the room (a removed player gets no new one from our server)
    def remove(identity)
      call("RemoveParticipant", { room: @room_name, identity: identity })
    end

    # Their microphone cut for everyone; only they can turn it back on (LiveKit lets nobody else do it)
    def mute(identity, track_sid)
      call("MutePublishedTrack", { room: @room_name, identity: identity, track_sid: track_sid, muted: true })
    end

    private

    def call(method_name, body)
      return false unless Server.configured?

      response = @sender.call(URI("#{Server.http_url}#{SERVICE_PATH}/#{method_name}"), body, admin_token)
      return true if response.is_a?(Net::HTTPSuccess)

      Rails.logger.warn("LiveKit #{method_name} refused: #{response.code} #{response.body}")
      false
    rescue *NETWORK_ERRORS => error
      Rails.logger.warn("LiveKit #{method_name} failed: #{error.class}: #{error.message}")
      false
    end

    def admin_token
      now = Time.current
      claims = { iss: Server.api_key, nbf: now.to_i, exp: (now + TOKEN_LIFETIME).to_i,
                 video: { room: @room_name, roomAdmin: true } }
      JWT.encode(claims, Server.api_secret, "HS256")
    end

    def send_request(uri, body, token)
      request = Net::HTTP::Post.new(uri, "Content-Type" => "application/json", "Authorization" => "Bearer #{token}")
      request.body = body.to_json
      Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https", open_timeout: TIMEOUT,
                                          read_timeout: TIMEOUT) { |http| http.request(request) }
    end
  end
end
