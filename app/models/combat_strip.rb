# The strip of the fighters of the game room. The fighters are the characters of the players and the NPCs and enemies
# with a token on the map of the board (those hidden from the players only for the game master); the initiative of
# each is the one saved on its token by the turn by turn (TurnByTurns), never a roll read in the feed: once the turn
# by turn ends, no roll stays. Those who have not rolled come after the others. Each fighter has its own place
# and its own initiative (Anthony's requests: one token each, and one roll each, enemies of the same kind too:
# « Guerrier gobelin 2 » rolls apart from « Guerrier gobelin »); on the same initiative, the enemies of a kind follow
# each other
class CombatStrip
  Fighter = Data.define(:character, :token, :side, :gauge, :armor_class, :attacks, :spell_slots)
  Group = Data.define(:key, :name, :side, :fighters, :initiative)

  # The key of a place of the strip, the one a fresh roll is shown by: a player's character by its character (one
  # place, with or without its token), a creature by its token
  def self.place_key(character, token)
    character.pc? || token.nil? ? "character-#{character.id}" : "token-#{token.id}"
  end

  NUMBERED_NAME = /\s+\d+\z/

  # The side a character fights on, its color everywhere in the room (CombatStripHelper::PORTRAIT_SIDE_CLASSES)
  def self.side_of(character)
    return :player if character.pc?

    character.npc? ? :npc : :enemy
  end

  def initialize(game_room)
    @game_room = game_room
    @game_table = game_room.game_table
  end

  def groups
    @groups ||= begin
      all_fighters = fighters
      all_fighters.map { |fighter| build_group(fighter, initiative_of(fighter)) }
                  .sort_by { |group| turn_order_key(group) }
    end
  end

  # Out of a fight, the strip shows everyone without an order of initiative: the players, then the NPCs and the
  # enemies, each by name
  def resting_groups
    groups.sort_by { |group| [group.side == :player ? 0 : 1, group.name, placement_of(group)] }
  end

  def conditions
    @game_table.conditions
  end

  # Who may frighten or grapple a fighter (a condition that has_source): the fighters of the strip, those the reader
  # sees
  def condition_sources
    groups.flat_map(&:fighters).map(&:character).uniq
  end

  # The place of an NPC or an enemy for its window (decision of Anthony, 5 December: « toujours les trois onglets »):
  # its place on the board, the one asked first (placed since the window opened, it is found all the same); off the
  # board, a place of its own, without token nor initiative
  def creature_group(character, place: nil)
    on_the_board = groups.select { |group| group.fighters.first.character == character }
    on_the_board.find { |group| group.key == place } || on_the_board.first ||
      build_group(fighter_of(character, self.class.side_of(character)), nil)
  end

  private

  def fighters
    player_fighters + placed_fighters
  end

  def player_fighters
    @game_room.party.reject(&:draft?).map do |character|
      fighter_of(character, :player, token: seen_tokens.find { |token| token.character_id == character.id })
    end
  end

  def placed_fighters
    seen_tokens.reject { |token| token.character.pc? }
               .map { |token| fighter_of(token.character, self.class.side_of(token.character), token:) }
  end

  def seen_tokens
    @seen_tokens ||= tokens_of_the_board_seen
  end

  def tokens_of_the_board_seen
    board_map = @game_table.board_map_seen_by(game_master: @game_room.game_master?)
    return [] unless board_map

    tokens = board_map.board_tokens.includes(character: { avatar_attachment: :blob }).to_a
    @game_room.game_master? ? tokens : tokens.reject(&:hidden?)
  end

  def fighter_of(character, side, token: nil)
    fields = side == :player ? @game_table.character_sheet_fields : @game_table.npc_sheet_fields
    Fighter.new(character:, token:, side:, gauge: gauge_of(character, fields),
                armor_class: character.armor_class_shown,
                attacks: attacks_of(character, fields),
                spell_slots: (side == :player ? character.spell_slot_pools : []))
  end

  # A creature's are in its sheet (CharacterVitals; TokenHitPoints for its token), a player's too
  def gauge_of(character, fields)
    return creature_gauge(character) unless character.pc?

    field = fields.find { |candidate| candidate["receives_damage"] }
    value = character.sheet.to_h[field["key"]] if field
    return unless value.is_a?(Hash) && value["max"].to_i.positive?

    { current: value["current"].to_i, max: value["max"].to_i }
  end

  def creature_gauge(character)
    points = character.hit_points
    { current: points["current"].to_i, max: points["max"].to_i } if points && points["max"].to_i.positive?
  end

  # A player's character attacks with the weapons it holds (CharacterSheets::WeaponAttacks); a creature with the
  # attacks of its sheet
  def attacks_of(character, fields)
    return CharacterSheets::WeaponAttacks.new(character).call if character.pc?

    field = fields.find { |candidate| candidate["type"] == "attacks" }
    Array(character.sheet.to_h[field["key"]]) if field
  end

  def kind_name(fighter)
    fighter.character.name.to_s.sub(NUMBERED_NAME, "")
  end

  def initiative_of(fighter)
    fighter.token&.initiative
  end

  def build_group(fighter, initiative)
    token = fighter.side == :player ? nil : fighter.token
    name = token ? token.displayed_name : fighter.character.name
    Group.new(key: self.class.place_key(fighter.character, token), name: name.to_s, side: fighter.side,
              fighters: [fighter], initiative:)
  end

  def turn_order_key(group)
    [group.initiative ? 0 : 1, -group.initiative.to_i, kind_name(group.fighters.first), placement_of(group)]
  end

  def placement_of(group)
    group.fighters.first.token&.placement.to_i
  end
end
