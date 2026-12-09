module RollRequests
  # The concentration of a player's character ended by the server (decision of Anthony, 5 December): its saving throw
  # failed after a damage (ConcentrationSave, AnswerRoller), or it fell to 0 hit points. Written in the feed like an end
  # by hand (concentration_ended, GameTables::CharacterConcentrationsController), and its line goes from the whole
  # table at once (game_tables/character_vitals/_streams). Nothing held: nothing to do
  class ConcentrationLoss
    def initialize(character)
      @character = character
      @game_table = character.game_table
    end

    def call
      spell = @character.concentration_spell
      return unless spell

      @character.update!(concentration_spell: nil)
      ChatMessage.record_event(@game_table, "concentration_ended", fighter: @character.name, spell:)
      send_to_the_table
    end

    private

    def send_to_the_table
      @game_table.in_its_language do
        streams = ApplicationController.render(partial: "game_tables/character_vitals/streams",
                                               formats: [:turbo_stream], locals: { character: @character })
        Turbo::StreamsChannel.broadcast_stream_to(@game_table, content: streams)
      end
      TurnByTurns::TurnCardSender.to_player_of(@character)
    end
  end
end
