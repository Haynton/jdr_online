# A character may have tokens on the maps of its table (MapLayouts::TokensCheck): deleted, its tokens leave them
# (GameMap#take_away_tokens_of), so that a map never names a character who is gone. A player character goes with its
# participation (a player removed from the table): the players see its token leave; not when the whole table goes
module PlacedOnMaps
  extend ActiveSupport::Concern

  included do
    scope :placeable_on_the_board, -> { of_game_master.or(pc.complete) }

    after_destroy :take_away_map_tokens
    after_destroy_commit :send_board_tokens_to_players, unless: :destroyed_with_its_table?
    after_update :become_one_of_a_kind, if: -> { saved_change_to_one_of_a_kind?(to: true) }
    after_update :give_each_token_its_own_sheet, if: -> { saved_change_to_one_of_a_kind?(to: false) }
    after_update_commit :send_new_look_to_players, if: lambda {
      saved_change_to_name? || saved_change_to_kind? || saved_change_to_one_of_a_kind?(to: true)
    }
  end

  def placeable_on_the_board?
    kind.in?(Character::GAME_MASTER_KINDS) || (pc? && complete?)
  end

  def one_of_a_kind?
    pc? || companion? || super
  end

  def tokens_beyond_one_a_map
    in_play = board_tokens.group(:game_map_id).count.values
    starting = game_table.game_maps.map do |game_map|
      game_map.layout.to_h.fetch("tokens", []).count { |token| token["character_id"] == id }
    end
    (in_play + starting).sum { |count| [count - 1, 0].max }
  end

  # Its name, its kind or its picture changed: its tokens on the board, at once, for the players and the game master
  def send_new_look_to_players
    board_map = game_table.board_game_map
    return unless board_map&.board_tokens&.exists?(character_id: id)

    sender = BoardTokensSender.new(game_table)
    sender.call([self])
    sender.send_game_master_tokens
  end

  private

  def destroyed_with_its_table?
    destroyed_by_association&.active_record == GameTable
  end

  def send_board_tokens_to_players
    BoardTokensSender.new(game_table).call if game_table.board_game_map
  end

  def become_one_of_a_kind
    keep_one_token_a_map
    take_the_sheet_of_its_token_on_the_board
    board_tokens.update_all(sheet: {})
  end

  def take_the_sheet_of_its_token_on_the_board
    board_sheet = board_tokens.find_by(game_map_id: game_table.board_game_map_id)&.sheet
    update_columns(sheet: board_sheet) if board_sheet.present?
  end

  def give_each_token_its_own_sheet
    board_tokens.update_all(sheet:)
  end

  def keep_one_token_a_map
    first_tokens = board_tokens.group(:game_map_id).minimum(:id).values
    board_tokens.where.not(id: first_tokens).destroy_all
    game_table.game_maps.where.not(layout: nil).find_each { |game_map| keep_first_starting_token(game_map) }
  end

  def keep_first_starting_token(game_map)
    starting_tokens = game_map.layout.fetch("tokens", [])
    own_tokens = starting_tokens.select { |token| token["character_id"] == id }
    return if own_tokens.size < 2

    game_map.update_columns(layout: game_map.layout.merge("tokens" => starting_tokens - own_tokens.drop(1)))
  end

  def take_away_map_tokens
    game_table.game_maps.where.not(layout: nil).find_each { |game_map| game_map.take_away_tokens_of(self) }
  end
end
