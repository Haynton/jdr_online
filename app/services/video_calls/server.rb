# The LiveKit server of the video calls, read from the environment: LiveKit Cloud for now, our own LiveKit server the
# day it is needed (decision of 1 December: only these three variables change, never the code). Without them (a
# computer of the team, the tests), the game room keeps the places of the people without the call
module VideoCalls
  module Server
    def self.url
      ENV.fetch("LIVEKIT_URL", nil).presence
    end

    def self.api_key
      ENV.fetch("LIVEKIT_API_KEY", nil).presence
    end

    def self.api_secret
      ENV.fetch("LIVEKIT_API_SECRET", nil).presence
    end

    # The API of the server answers on the same address as its calls, by HTTPS (wss:// becomes https://)
    def self.http_url
      url&.sub(/\Aws/, "http")
    end

    def self.configured?
      [url, api_key, api_secret].all?
    end
  end
end
