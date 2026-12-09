module TurnAttacks
  # The damage of an attack of a creature taken from the hit points of who it hits (decision of Anthony, 5 December:
  # « les dégâts des créatures sur les PV des joueurs »): a player's character, its temporary hit points first and
  # its death saving throws followed (CharacterVitals), or a companion, its hit points on its sheet (TokenHitPoints).
  # As a player's attack on a creature (WeaponAttack): once the defenses of the target applied to the type of the
  # attack (DamageDefenses, with those granted to a player's character: CharacterDamageDefenses), at once, the game
  # master giving it back from the feed (FeedUndos::CreatureDamage). A critical hit taken at 0 counts its failures
  # (CharacterDeathSaves#follow_a_critical_hit_at_zero). Locks the character of the target: two damages at once never
  # read the same hit points
  class DamageTaken
    # A target that has hit points to lose: the others (a template without them) keep the roll alone
    def self.applies_to?(token)
      character = token.character
      (character.pc? ? character.hit_points : token.hit_points).present?
    end

    def initialize(token, damage_type)
      @token = token
      @character = token.character
      @damage_type = damage_type
    end

    # The params of the line of the feed: the damage taken, what was rolled when a defense changed it (as the feed says
    # it, DamageDefensesHelper), what it really took of the hit points and of the temporary hit points.
    # extra: the damages of other types of the same attack, [total, type] each, against the defenses of their type
    def take(rolled_total, critical: false, extra: [])
      @character.lock!
      @death_save_events = CharacterSheets::DeathSaveEvents.new(@character) if @character.pc?
      defended = defend([[rolled_total, @damage_type], *extra])
      rolled_total += extra.sum(&:first)
      before = remaining
      lose_hit_points(defended.total)
      @character.follow_a_critical_hit_at_zero if critical && wounded_at_zero?(before, defended.total)
      @ended_stance = @character.stance_ended_by_fall if @character.pc?
      @character.save!
      damage_params(defended, rolled_total).merge(taken_since(before))
    end

    # The death saving throws the damage changed, and the stance it ended, written in the feed after its own line
    def record_death_saves
      @death_save_events&.record
      return unless @ended_stance

      ChatMessage.record_event(@character.game_table, "stance_ended", fighter: @character.name,
                                                                      stance: @ended_stance["label"])
    end

    private

    def defend(damages)
      parts = damages.map { |total, type| @character.damage_defenses.apply(total, type) }
      DamageDefenses::Result.new(total: parts.sum(&:total), defenses: parts.flat_map(&:defenses).uniq)
    end

    # A player's character already at 0 that some of the damage reached, past its defenses and temporary hit points
    def wounded_at_zero?(before, damage)
      @character.pc? && before.first.zero? && damage > before.last - remaining.last
    end

    def lose_hit_points(damage)
      @character.pc? ? @character.change_hit_points(-damage) : @token.change_hit_points(-damage)
    end

    def remaining
      hit_points = @character.pc? ? @character.hit_points : @token.hit_points
      [hit_points["current"].to_i, (@character.pc? ? @character : @token).temporary_hit_points]
    end

    def taken_since(before)
      now = remaining
      { hit_points_taken: before.first - now.first, temporary_hit_points_taken: before.last - now.last }
    end

    def damage_params(defended, rolled_total)
      return { damage: defended.total } if defended.defenses.empty?

      { damage: defended.total, defenses: defended.defenses, rolled_damage: rolled_total }
    end
  end
end
