# The strip of the fighters of the game room, first version (tried on the local branch style/testing-combat-strip:
# nothing is saved, nothing is shared yet; the dice of the server, the live updates and the state of the tokens come
# with the combat branch). The fighters are the characters of the players and the NPCs and enemies with a token on
# the map of the board (those hidden from the players only for the game master); their order comes from the last
# initiative rolled for them in the panel « Dés » (DiceRolls::InitiativeRecorder, read in the feed); those who have
# not rolled have no initiative and come after them. Each fighter has its own place
# and its own initiative (Anthony's requests: one token each, and one roll each, enemies of the same kind too:
# « Guerrier gobelin 2 » rolls apart from « Guerrier gobelin »); on the same initiative, the enemies of a kind follow
# each other
class CombatStrip
  Fighter = Data.define(:character, :token, :side, :gauge, :armor_class, :attacks, :spell_slots)
  Group = Data.define(:key, :name, :side, :fighters, :initiative)

  NUMBERED_NAME = /\s+\d+\z/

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

  RANKS_ID = "combat-initiative-ranks".freeze

  # After a roll of initiative, the strip of the game master gets the new order at once, on their own stream: the rank
  # of each place and the name said to screen readers (« Elowen, initiative 13 »)
  def self.broadcast_initiative_ranks(game_table)
    participation = game_table.participations.find_by(role: :game_master)
    return unless participation

    Turbo::StreamsChannel.broadcast_replace_to(
      game_table, GameTableChannel::GAME_MASTER_AUDIENCE,
      target: RANKS_ID, partial: "game_rooms/combat_initiative_ranks",
      locals: { combat_strip: new(GameRoom.new(participation)) }
    )
  end

  # By the key of each group: its rank in the order of initiative and its initiative
  def initiative_ranks
    groups.each_with_index.to_h { |group, index| [group.key, { rank: index, initiative: group.initiative }] }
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
               .map { |token| fighter_of(token.character, token.character.npc? ? :npc : :enemy, token:) }
  end

  def seen_tokens
    @seen_tokens ||= tokens_of_the_board_seen
  end

  def tokens_of_the_board_seen
    board_map = @game_table.board_map_seen_by(game_master: @game_room.game_master?)
    return [] unless board_map

    tokens = board_map.board_tokens.includes(:character).to_a
    @game_room.game_master? ? tokens : tokens.reject(&:hidden?)
  end

  def fighter_of(character, side, token: nil)
    fields = side == :player ? @game_table.character_sheet_fields : @game_table.npc_sheet_fields
    Fighter.new(character:, token:, side:, gauge: gauge_of(character, fields),
                armor_class: character.armor_class_shown,
                attacks: attacks_of(character, fields),
                spell_slots: (side == :player ? character.spell_slot_pools : []))
  end

  def gauge_of(character, fields)
    field = fields.find { |candidate| candidate["receives_damage"] }
    value = character.sheet.to_h[field["key"]] if field
    return unless value.is_a?(Hash) && value["max"].to_i.positive?

    { current: value["current"].to_i, max: value["max"].to_i }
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
    fighter.token&.initiative || rolled_initiatives[fighter.character.id]
  end

  # By the id of the character, its latest roll (the rolls come the oldest first)
  def rolled_initiatives
    @rolled_initiatives ||= ChatMessage.initiative_rolls_of(@game_table).to_h
  end

  def build_group(fighter, initiative)
    token = fighter.side == :player ? nil : fighter.token
    key = token ? "token-#{token.id}" : "character-#{fighter.character.id}"
    name = token ? token.displayed_name : fighter.character.name
    Group.new(key:, name: name.to_s, side: fighter.side, fighters: [fighter], initiative:)
  end

  def turn_order_key(group)
    [group.initiative ? 0 : 1, -group.initiative.to_i, kind_name(group.fighters.first), placement_of(group)]
  end

  def placement_of(group)
    group.fighters.first.token&.placement.to_i
  end
end
