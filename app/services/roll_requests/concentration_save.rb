module RollRequests
  # The saving throw a player's character makes when it is hurt while concentrating (decision of Anthony, 5 December,
  # the rule of the template: « une sauvegarde de Constitution après des dégâts : DD 10 ou la moitié des dégâts si
  # plus haut, 30 au plus »): the server asks it itself, like a roll of the game master (Sender: the window of the
  # player, the follow-up of the game master), the field and the difficulty the template declares
  # (spell_casting.concentration_save, SpellCasting), in the mode an option picked gives (« Esprit occulte »: advantage,
  # Character#concentration_save_mode_key). Its failure ends the concentration (AnswerRoller,
  # ConcentrationLoss). Fallen to 0 hit points, the character can no longer concentrate: it ends at once, without a
  # roll. A template that asks no such saving throw, or a damage of 0, changes nothing
  class ConcentrationSave
    def initialize(character, damage)
      @character = character
      @damage = damage.to_i
      @spell_casting = character.game_table.spell_casting
    end

    def call
      return unless @character.concentration_spell && @damage.positive? && @spell_casting.concentration_save_field
      return ConcentrationLoss.new(@character).call if @character.at_zero_hit_points?

      Sender.new(game_master, asked).call
    rescue Sender::InvalidRequest
      nil
    end

    private

    def game_master
      @character.game_table.participations.game_master.first
    end

    def asked
      { participation_ids: [@character.participation_id], field_key: @spell_casting.concentration_save_field,
        difficulty: @spell_casting.concentration_save_difficulty(@damage), purpose: RollRequest::CONCENTRATION,
        mode_key: @character.concentration_save_mode_key }
    end
  end
end
