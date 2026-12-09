module GeneralActions
  # A stance taken from the window « Actions » on its turn (the rage, decision of Anthony of 9 December): the same as
  # from « Ma fiche » (CharacterStances), a use of its resource and the action of the turn it declares, under the lock
  # of the turn by turn as the other general actions
  class TakeStance < Take
    PREFIX = "stance:".freeze

    def self.chosen?(choice)
      choice.to_s.start_with?(PREFIX)
    end

    def call
      ActiveRecord::Base.transaction do
        lock_the_turn
        character = @token.character.lock!
        declared = character.stances.find { |stance| "#{PREFIX}#{stance['key']}" == @choice } or raise Refused
        raise Refused if character.stance_refusal(declared)

        spend(declared["turn_action"])
        raise Refused if character.take_stance(declared)

        character.save!
        ChatMessage.record_event(@game_table, "stance_taken", fighter: character.name, stance: declared["label"])
      end
    end
  end
end
