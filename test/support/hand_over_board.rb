# A board for the tests of what a player hands over within reach (HandOverReach): a hall of 10 × 10 cells put on the
# board of @game_table, and a token shown for each character at its cell
module HandOverBoard
  def place_on_a_board(cells_by_character)
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    hall = @game_table.game_maps.create!(name: "Salle", columns: 10, rows: 10,
                                         layout: MapTemplate::BLANK_LAYOUT.merge("floors" => floors))
    @game_table.update!(board_game_map: hall)
    cells_by_character.to_h do |character, (column, row)|
      [character, hall.board_tokens.create!(character:, column:, row:, hidden: false)]
    end
  end
end
