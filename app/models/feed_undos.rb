# The registry of the lines of the feed of a game room the game master may undo (decision of Anthony: « Annuler » on
# a line of the feed, for a mistake of a player or of the game master). One class per kind of line in
# app/models/feed_undos (FeedUndos::Base): the events it undoes (EVENT_KEYS), what it puts back (call), the question
# asked before (question, its texts under SCOPE). A line undone stays in the feed, struck through
# (ChatMessage#undone_at). A new kind: its class, its line in ALL
module FeedUndos
  # A line that may not be undone any more: already undone
  class Refused < StandardError; end

  ALL = [FeedUndos::WeaponAttack, FeedUndos::GeneralAction, FeedUndos::ItemUse, FeedUndos::WeaponSwap,
         FeedUndos::SpellCast, FeedUndos::CreatureDamage].freeze

  # The class that undoes this line, nil for a line nobody undoes (a message, an item given)
  def self.of(line)
    ALL.find { |undo| undo::EVENT_KEYS.include?(line.event_key) } if line.event?
  end

  # « Annuler » is offered on a line not undone yet, that keeps what to put back
  def self.offered?(line)
    undo = of(line)
    undo.present? && undo.undoable?(line.event_params) && !line.undone?
  end
end
