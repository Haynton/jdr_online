module DiceRolls
  # A roll of initiative asked from the panel « Dés » of the game room, by the rule the template declares
  # (character_fields.dice_rolls.initiative: a die, plus a field of the sheet of a character, another of the sheet of
  # an NPC): rolled by the server (Roller), then written in the feed of the table (ChatMessage) under the name of the
  # character. A player rolls for their own character; the game master for the NPCs and enemies of the table only
  # (decision of 26 November: each player rolls their own), and may roll hidden. The mode of the panel (advantage)
  # applies on the die of the initiative. Anything else raises Roller::InvalidRoll. A roll of the feed only: the order
  # of the turn by turn comes from the rolls it asks for (TurnByTurns)
  class InitiativeRecorder
    include Modes

    # asked: what the panel sends (character_id, mode_key, hidden)
    def initialize(participation, asked, random: Random.new)
      @participation = participation
      @game_table = participation.game_table
      @rule = @game_table.dice_rolls["initiative"]
      @asked = asked
      @random = random
    end

    def call
      raise Roller::InvalidRoll, "the template has no initiative" unless @rule

      character = rolling_character
      awaited = TurnByTurns::AwaitedInitiative.new(@game_table)
      token = awaited.token_of(character)
      raise Roller::InvalidRoll, "no roll of initiative awaited" unless token

      mode = declared_mode(@game_table, @asked[:mode_key])
      result = roll(character, mode)
      raise Roller::InvalidRoll, "rolled meanwhile" unless awaited.fill(token, result.total)

      record(character, result, mode).tap { tell_the_table(token) }
    end

    private

    def roll(character, mode)
      modifier = InitiativeModifier.new(@rule).of(character)
      Roller.new(count: 1, sides: @rule["sides"], bonus: modifier, mode:, random: @random).call
    end

    # The strip of the game master shows the roll a moment; the window of the player who rolled here closes, the
    # others stay as they are (another player may be typing a roll)
    def tell_the_table(token)
      strips = TurnByTurns::StripSender.new(@game_table)
      strips.to_game_master(rolled: CombatStrip.place_key(token.character, token))
      strips.to_players
      TurnByTurns::InitiativePromptsSender.new(@game_table).to(token.character.participation) if token.character.pc?
    end

    def record(character, result, mode)
      ChatMessage.record_event(@game_table, :initiative_rolled, game_master_only: hidden?,
                                                                label: @rule["label"], character: character.name,
                                                                character_id: character.id,
                                                                notation: notation(result, mode),
                                                                **Animation.params(result))
    end

    def rolling_character
      character = @participation.game_master? ? table_character : @participation.character
      raise Roller::InvalidRoll, "no character to roll for" if character.nil? || character.draft?

      character
    end

    def table_character
      @game_table.npcs.find_by(id: @asked[:character_id])
    end

    def hidden?
      @asked[:hidden] && @participation.game_master?
    end
  end
end
