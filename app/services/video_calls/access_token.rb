# The token that lets one person of a table into the room of its video call. LiveKit checks it when the person comes
# in: a JWT signed with the secret of our LiveKit API (HS256), which says who comes in (their participation at the
# table, the same identity as their place on the page), into which room (the secret token of the table) and what they
# may do there. A token is only read at the entrance: it lasts a few minutes, and the page asks for a new one each time
# it joins the call (GameTables::VideoTokensController)
module VideoCalls
  class AccessToken
    LIFETIME = 10.minutes

    def self.identity_of(participation)
      "participation-#{participation.id}"
    end

    def initialize(participation, now: Time.current)
      @participation = participation
      @now = now
    end

    def call
      JWT.encode(claims, Server.api_secret, "HS256")
    end

    private

    def claims
      {
        iss: Server.api_key,
        sub: self.class.identity_of(@participation),
        name: @participation.user.username,
        nbf: @now.to_i,
        exp: (@now + LIFETIME).to_i,
        video: room_permissions
      }
    end

    # Everyone at the table may show their camera and their voice and see and hear the others; nobody manages the room
    # or writes their own name or attributes from the browser (Julien's review of 1 December: that right also let them
    # change their name in LiveKit). Removing someone, muting them for all, announcing an aside go through our
    # server, which checks first
    def room_permissions
      {
        room: @participation.game_table.video_room_token,
        roomJoin: true,
        canPublish: true,
        canSubscribe: true
      }
    end
  end
end
