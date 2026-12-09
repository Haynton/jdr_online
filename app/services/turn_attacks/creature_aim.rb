module TurnAttacks
  # What the window « Attaquer » of an NPC or an enemy has chosen when it opens: the attack asked by its tile; else,
  # aimed at the character that left its reach (its attack of opportunity, in melee) or at the target of its last
  # attack on this turn (LastTarget), an attack that reaches it, the same as before first; else its first attack
  class CreatureAim
    Aim = Data.define(:target_id, :attack_index)

    def initialize(token, attacks, targets, reaction:)
      @attacks = attacks
      @targets = targets
      @reaction = reaction
      @last = LastTarget.new(token)
    end

    def call(asked)
      target_id = @reaction&.event_params&.dig("target_token_id") || @last.id
      Aim.new(target_id:, attack_index: asked_attack(asked) || attack_reaching(target_id) || @attacks.first&.last)
    end

    private

    def asked_attack(asked) = (asked if @attacks.any? { |_attack, index| index == asked })

    # An attack of opportunity is a melee one
    def out_of_melee?(attack) = @reaction && !attack["reach"].is_a?(Numeric)

    def attack_reaching(target_id)
      target = @targets.find { |candidate| candidate.token.id == target_id }
      return unless target

      reaching = @attacks.reject { |attack, _index| target.status(attack) == :out || out_of_melee?(attack) }
      (reaching.find { |attack, _index| attack["name"] == @last.attack_name } || reaching.first)&.last
    end
  end
end
