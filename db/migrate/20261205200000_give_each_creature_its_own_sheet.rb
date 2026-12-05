# One creature, one sheet (docs/fiches-creatures.md, decisions of Anthony, 5 December): an NPC or an enemy put as
# copies (one sheet, several tokens, each keeping its own copy of the sheet) becomes as many creatures one of a kind.
# On each map, its n-th token is its n-th creature, the same from one map to the other (« la même partout »: the
# goblin 2 of the cave and the goblin 2 of the village are one creature, its hit points following it). The first keeps
# the sheet of the copy, the others are new sheets made from it. Each creature takes what its token kept (its sheet with
# its hit points, its conditions, its own name), from its token touched last when it stands on several maps. The tokens
# of the drawings of the maps (layout "tokens", where the board starts from) follow, in their order: they were copied
# to the board in that order (BoardTokenCopier). A copy without tokens becomes a creature not put yet. The numbers the
# players read (« Gobelin 2 ») and the letters of the game master (A, B) are counted by name from now on, no longer by
# sheet nor for the whole map (GameMap#take_token_number, #take_token_placement): each counter of numbers of a map goes
# to the name of its character, the highest kept, so that no number is given twice; the letters are given again by
# name, in the order the tokens were put
class GiveEachCreatureItsOwnSheet < ActiveRecord::Migration[8.1]
  # Copies of the tables, independent of the models: this migration must still run when they change
  class MigrationCharacter < ActiveRecord::Base
    self.table_name = "characters"
  end

  class MigrationToken < ActiveRecord::Base
    self.table_name = "board_tokens"
  end

  class MigrationMap < ActiveRecord::Base
    self.table_name = "game_maps"
  end

  class MigrationAttachment < ActiveRecord::Base
    self.table_name = "active_storage_attachments"
  end

  CREATURE_KINDS = %w[npc monster].freeze
  COLUMNS_NOT_COPIED = %w[id created_at updated_at].freeze

  def up
    MigrationCharacter.where(kind: CREATURE_KINDS, one_of_a_kind: false).find_each do |copy|
      split_into_creatures(copy)
    end
    MigrationMap.find_each { |map| count_by_name(map) }
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end

  private

  # creatures: the n-th creature of the copy, made when a map first needs it; tokens: the tokens of each, on every map
  def split_into_creatures(copy)
    creatures = [copy]
    tokens = Hash.new { |hash, index| hash[index] = [] }
    MigrationMap.where(game_table_id: copy.game_table_id).order(:id).each do |map|
      share_the_tokens_of_the_map(map, copy, creatures, tokens)
    end
    tokens.each { |index, tokens_of_the_creature| take_what_its_token_kept(creatures[index], tokens_of_the_creature) }
    copy.update_columns(one_of_a_kind: true)
  end

  def share_the_tokens_of_the_map(map, copy, creatures, tokens)
    board_tokens = MigrationToken.where(game_map_id: map.id, character_id: copy.id).order(:id).to_a
    board_tokens.each_with_index do |token, index|
      tokens[index] << token
      token.update_columns(character_id: creature_at(index, copy, creatures).id)
    end
    give_the_drawn_tokens(map, copy, creatures)
  end

  def give_the_drawn_tokens(map, copy, creatures)
    drawn_tokens = map.layout.is_a?(Hash) ? Array(map.layout["tokens"]) : []
    index = -1
    shared = drawn_tokens.map do |token|
      next token unless token.is_a?(Hash) && token["character_id"] == copy.id

      token.merge("character_id" => creature_at(index += 1, copy, creatures).id)
    end
    map.update_columns(layout: map.layout.merge("tokens" => shared)) unless index.negative?
  end

  def creature_at(index, copy, creatures)
    creatures[index] ||= new_creature_from(copy)
  end

  # Its picture is the same file, not a copy of it
  def new_creature_from(copy)
    creature = MigrationCharacter.create!(copy.attributes.except(*COLUMNS_NOT_COPIED).merge("one_of_a_kind" => true))
    MigrationAttachment.where(record_type: "Character", record_id: copy.id).find_each do |attachment|
      MigrationAttachment.create!(attachment.attributes.except("id", "created_at").merge("record_id" => creature.id))
    end
    creature
  end

  def count_by_name(map)
    names = MigrationCharacter.where(game_table_id: map.game_table_id).pluck(:id, :name).to_h
    counters = numbers_by_name(map, names)
    letters_by_name(map, names).each { |name, placed| counters[name] = counters.fetch(name, {}).merge("placed" => placed) }
    map.update_columns(token_counters: counters)
  end

  def numbers_by_name(map, names)
    map.token_counters.each_with_object({}) do |(character_id, counter), by_name|
      name = names[character_id.to_i] or next
      by_name[name] = { "revealed" => [by_name.dig(name, "revealed").to_i, counter["revealed"].to_i].max }
    end
  end

  # A player's token has none (placement 0)
  def letters_by_name(map, names)
    placed = Hash.new(0)
    MigrationToken.where(game_map_id: map.id).where("placement > 0").order(:placement, :id).each do |token|
      token.update_columns(placement: placed[names[token.character_id]] += 1)
    end
    placed
  end

  # The sheet, the conditions and the name now live on the creature alone: its tokens keep nothing of them
  def take_what_its_token_kept(creature, tokens_of_the_creature)
    token = tokens_of_the_creature.max_by(&:updated_at)
    kept = { conditions: token.conditions }
    kept[:sheet] = token.sheet if token.sheet.present?
    kept[:name] = token.name if token.name.present?
    creature.update_columns(kept)
    MigrationToken.where(id: tokens_of_the_creature.map(&:id)).update_all(name: nil, sheet: {}, conditions: [])
  end
end
