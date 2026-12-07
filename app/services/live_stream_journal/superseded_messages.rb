module LiveStreamJournal
  # The messages a page missed, without those a later one undoes: a piece replaced again further on (a strip drawn at
  # each turn) is sent once, in its last state. Less to send, and the effects of a piece (its dice, their sound) play
  # once. Only a message of one turbo stream that replaces or updates one target is left out
  class SupersededMessages
    # What a later action on the same target covers: a replace redraws the element, an update only its content
    COVERED_BY = { "replace" => %w[replace update], "update" => %w[update] }.freeze
    STREAM_TAG = /<turbo-stream[\s>]/
    OPENING_TAG = /\A\s*<turbo-stream([^>]*)>/

    def initialize(messages)
      @messages = messages
    end

    # messages: [position, content] pairs, in order
    def call
      covered = Hash.new { |hash, target| hash[target] = [] }
      @messages.reverse.reject { |_position, content| superseded?(content, covered) }.reverse
    end

    private

    def superseded?(content, covered)
      action, target = action_and_target(content)
      return false unless action

      superseded = covered[target].include?(action)
      covered[target] |= COVERED_BY.fetch(action, [])
      superseded
    end

    def action_and_target(content)
      return unless content.scan(STREAM_TAG).one?

      attributes = content[OPENING_TAG, 1].to_s.scan(/([\w-]+)="([^"]*)"/).to_h
      [attributes["action"], attributes["target"]] if attributes["target"] && COVERED_BY.key?(attributes["action"])
    end
  end
end
