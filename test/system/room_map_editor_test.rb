require "application_system_test_case"

# The map editor of the game room: a refresh of the room sent by the server while the game master edits the map (a
# level given, broadcast_refresh_to) waits until the editor closes, rather than closing it and losing its changes; a
# pawn a player moves meanwhile moves in the editor too, and stays where the player put it at « Terminer »; the tokens
# leave the map when the way it is made changes
class RoomMapEditorLiveTest < ApplicationSystemTestCase
  setup do
    @game_master = User.create!(email: "maitre@example.com", username: "maitre", password: TEST_PASSWORD, locale: "fr")
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template: sheet_template,
                                    template_snapshot: sheet_template.snapshot)
    @game_table.participations.create!(user: @game_master, role: :game_master)
    floors = (0..19).to_a.product((0..14).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    tavern = @game_table.game_maps.create!(name: "Taverne", columns: 20, rows: 15,
                                           layout: MapTemplate::BLANK_LAYOUT.merge("floors" => floors))
    @game_table.update!(board_game_map: tavern)
    sign_in_as_game_master
  end

  test "a refresh of the room waits while the map is edited, and comes once the editor closes" do
    visit game_table_path(@game_table)
    find("button[aria-label='Éditeur de carte']").click
    assert_selector "[data-room-map-editor-target=editor]"
    page.execute_script("document.body.dataset.testMark = 'before'")
    # Turbo asks before a visit (turbo:before-visit), a moment after the refresh (it gathers the refreshes of a page):
    # whether the editor held it is noted then
    page.execute_script(<<~JS)
      window.addEventListener("turbo:before-visit", (event) => { window.refreshHeld = event.defaultPrevented })
      Turbo.session.refresh(window.location.href)
    JS

    assert_refresh_announced
    assert page.evaluate_script("window.refreshHeld")
    assert_selector "body[data-test-mark=before] [data-editing-map] [data-room-map-editor-target=editor]"
    click_on "Annuler"
    assert_no_selector "body[data-test-mark]"
    assert_no_selector "[data-editing-map]"
  end

  test "a pawn moved by a player while the map is edited moves in the editor, and stays there at « Terminer »" do
    player = User.create!(email: "joueur@example.com", username: "joueur", password: TEST_PASSWORD, locale: "fr")
    aria = @game_table.participations.create!(user: player, role: :player)
                      .create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Aria")
    token = @game_table.board_game_map.board_tokens.create!(character: aria, column: 1, row: 1, hidden: false)
    visit game_table_path(@game_table)
    # The stream of the table, the one of the game master or of the player, and the personal one
    assert_selector ":is(table-stream-source, turbo-cable-stream-source)[connected]", visible: false, count: 3
    find("button[aria-label='Éditeur de carte']").click
    assert_selector "[data-editing-map]"

    token.update!(column: 4, row: 2)
    BoardTokensSender.new(@game_table).send_game_master_tokens

    assert_edited_token_at(token, [4, 2])
    click_on "Terminer"
    assert_no_selector "[data-editing-map]"
    assert_equal [4, 2], token.reload.values_at(:column, :row)
  end

  test "the tokens leave the map when it changes from drawn to a picture, and come back with « Annuler »" do
    goblin = @game_table.characters.create!(kind: :monster, name: "Gobelin")
    @game_table.board_game_map.board_tokens.create!(character: goblin, column: 1, row: 1, hidden: false)
    visit game_table_path(@game_table)
    find("button[aria-label='Éditeur de carte']").click
    assert_selector "[data-editing-map]"
    assert_edited_tokens_count(1)

    find("label[title='Utiliser une image']").click
    assert_edited_tokens_count(0)
    find("[data-room-map-editor-target=undoButton]").click
    assert_edited_tokens_count(1)
  end

  test "back from a picture to Draw, the grid and the drawing are those from before the picture" do
    @game_table.board_game_map.image.attach(io: file_fixture("wide.jpg").open, filename: "wide.jpg")
    visit game_table_path(@game_table)
    find("button[aria-label='Éditeur de carte']").click
    assert_selector "[data-editing-map]"
    wait_for_picture_proportions

    find("label[title='Utiliser une image']").click
    # A picture wider than the grid: fewer rows, the drawing cut with them, once the game master says yes
    within("#confirm-dialog[open]") { find("button[value=confirm]").click }
    assert_edited_grid(20, 11, floors: 220)
    find("label[title='Dessiner']").click

    assert_edited_grid(20, 15, floors: 300)
  end

  private

  # Read by the editor once the picture is loaded: before, the grid would not follow it
  def wait_for_picture_proportions
    page.document.synchronize do
      ratio = page.evaluate_script(<<~JS)
        window.Stimulus.getControllerForElementAndIdentifier(
          document.querySelector("[data-controller~=room-map-editor]"), "room-map-editor").pictureRatio
      JS
      raise Capybara::ExpectationNotMet, "the picture is not loaded yet" unless ratio
    end
  end

  def assert_edited_grid(columns, rows, floors:)
    page.document.synchronize do
      map = find("[data-room-map-editor-target=map]", visible: :all)
      edited = [map["data-map-preview-columns-value"].to_i, map["data-map-preview-rows-value"].to_i,
                JSON.parse(map["data-map-preview-layout-value"])["floors"].size]
      expected = [columns, rows, floors]
      raise Capybara::ExpectationNotMet, "#{edited} in the editor, #{expected} expected" unless edited == expected
    end
  end

  def assert_edited_tokens_count(count)
    page.document.synchronize do
      layout = JSON.parse(find("[data-room-map-editor-target=map]", visible: :all)["data-map-preview-layout-value"])
      edited = layout.fetch("tokens", []).size
      raise Capybara::ExpectationNotMet, "#{edited} tokens in the editor, #{count} expected" unless edited == count
    end
  end

  def assert_edited_token_at(token, cell)
    page.document.synchronize do
      layout = JSON.parse(find("[data-room-map-editor-target=map]", visible: :all)["data-map-preview-layout-value"])
      edited = layout["tokens"].find { |edited_token| edited_token["board_token_id"] == token.id }
      raise Capybara::ExpectationNotMet, "the pawn is not followed" unless edited&.values_at("column", "row") == cell
    end
  end

  def assert_refresh_announced
    page.document.synchronize do
      raise Capybara::ExpectationNotMet, "no refresh announced" if page.evaluate_script("window.refreshHeld").nil?
    end
  end

  def sign_in_as_game_master
    visit new_user_session_path
    fill_in "user_email", with: "maitre@example.com"
    fill_in "user_password", with: TEST_PASSWORD
    find("input[type=submit]").click
    assert_selector "#side-nav"
  end
end
