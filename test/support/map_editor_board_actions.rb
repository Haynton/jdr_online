# What a system test does with the pointer on the board of a map editor: aim at a cell, hover it, drag from one cell
# to another, click it, read the cursor. A cell of the drawing is 24 units wide (square_grid.js)
module MapEditorBoardActions
  private

  # The board aimed at: the one of « Mes cartes », unless the test says another (the map of the game room)
  def board_selector
    "svg[data-map-editor-target=board]"
  end

  # A first small step (past the 5 px of a click) before the jump: the drag starts on the cell pressed
  def drag_on_board(from:, to:, while_held: nil)
    start_x, start_y = board_cell_point(*from)
    end_x, end_y = board_cell_point(*to)
    actions = page.driver.browser.action.move_to_location(start_x, start_y).click_and_hold
                  .move_to_location(start_x + 4, start_y + 4).move_to_location(end_x, end_y)
    actions = actions.send_keys(while_held) if while_held
    actions.release.perform
  end

  def click_board_cell(column, row)
    page.driver.browser.action.move_to_location(*board_cell_point(column, row)).click.perform
  end

  def hover_board_cell(column, row)
    page.driver.browser.action.move_to_location(*board_cell_point(column, row)).perform
  end

  def assert_board_cursor(cursor)
    page.document.synchronize do
      shown = page.evaluate_script("document.querySelector('#{board_selector}').style.cursor")
      raise Capybara::ExpectationNotMet, "cursor #{shown.inspect}, #{cursor.inspect} expected" unless shown == cursor
    end
  end

  def board_cell_point(column, row)
    point = page.evaluate_script(<<~JS, find(board_selector).native, column, row)
      (function (board, column, row) {
        const point = new DOMPoint((column + 0.5) * 24, (row + 0.5) * 24).matrixTransform(board.getScreenCTM())
        return [point.x, point.y]
      })(arguments[0], arguments[1], arguments[2])
    JS
    point.map(&:round)
  end
end
