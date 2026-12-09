module RollRequests
  # The saving throws the characters of the players make when they are hurt while concentrating (decision of Anthony,
  # 5 December, the rule of the template: DD 10 or half the damage if higher, 30 at most): asked by the server itself,
  # one request for all those hurt at once (a breath), each against the difficulty of its own damage and in its own
  # mode (« Esprit occulte »: advantage), on its answer (decision of Anthony of 9 December). Its failure ends the
  # concentration (AnswerRoller, ConcentrationLoss). Fallen to 0 hit points, it ends at once, without a roll
  class ConcentrationSave
    # wounds: the damage each character took, { character => damage }
    def initialize(wounds)
      @wounds = wounds.select { |character, damage| character&.concentration_spell && damage.to_i.positive? }
      @game_table = @wounds.keys.first&.game_table
    end

    def call
      return if @wounds.empty? || !spell_casting.concentration_save_field

      fallen, standing = @wounds.keys.partition(&:at_zero_hit_points?)
      fallen.each { |character| ConcentrationLoss.new(character).call }
      Sender.new(game_master, asked(standing)).call if standing.any?
    rescue Sender::InvalidRequest
      nil
    end

    private

    def spell_casting
      @spell_casting ||= @game_table.spell_casting
    end

    def game_master
      @game_table.participations.game_master.first
    end

    # The request keeps a difficulty and a mode shared by all, for its window and its follow-up
    def asked(characters)
      own = characters.to_h { |character| [character.participation_id, own_roll(character)] }
      { participation_ids: own.keys, field_key: spell_casting.concentration_save_field,
        purpose: RollRequest::CONCENTRATION, own:, **shared(own.values) }
    end

    def own_roll(character)
      { difficulty: spell_casting.concentration_save_difficulty(@wounds[character].to_i),
        mode_key: character.concentration_save_mode_key }
    end

    def shared(rolls)
      %i[difficulty mode_key].to_h { |key| [key, rolls.map { |roll| roll[key] }.uniq.one? ? rolls.first[key] : nil] }
    end
  end
end
