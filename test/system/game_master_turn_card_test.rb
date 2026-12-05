require "application_system_test_case"

# The card of the fighter whose turn it is, for the game master (decision of Anthony, 5 December: « le MJ doit avoir
# aussi la carte de ses PNJ et ennemis quand il joue »), in the middle of the bottom of the room like a player's: its
# picture opens its quick sheet above the card, Escape or a click on the board closes it; « Tour suivant » moves the
# card on to the next fighter, at once, the pictures of the strip sliding (turn_strip_moves.js); « Fin du tour par tour »
# is behind the round pill
class GameMasterTurnCardTest < ApplicationSystemTestCase
  setup do
    game_master = User.create!(email: "maitre@example.com", username: "maitre", password: TEST_PASSWORD, locale: "fr")
    player = User.create!(email: "joueur@example.com", username: "joueur", password: TEST_PASSWORD, locale: "fr")
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template:,
                                    template_snapshot: sheet_template.snapshot)
    @game_table.participations.create!(user: game_master, role: :game_master)
    aria = @game_table.participations.create!(user: player, role: :player)
                      .create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Aria")
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    tavern = @game_table.game_maps.create!(name: "Taverne", columns: 10, rows: 10,
                                           layout: MapTemplate::BLANK_LAYOUT.merge("floors" => floors))
    BoardMapChanger.new(@game_table, tavern).call
    goblin = @game_table.characters.create!(kind: :monster, name: "Gobelin")
    tavern.board_tokens.create!(character: aria, column: 2, row: 2, hidden: false)
    tavern.board_tokens.create!(character: goblin, column: 7, row: 7, hidden: false)
    TurnByTurns::Starter.new(@game_table.reload, with_initiative: false).call
    TurnByTurns::Ready.new(@game_table.reload).call
  end

  test "the card of the one whose turn it is; its picture opens its quick sheet, a click on the board closes it" do
    open_room_as_game_master

    within("#game-room-turn-card") do
      assert_selector "h2", text: "Aria"
      find("button[aria-label='Fiche rapide de Aria']").click
    end
    assert_selector "section[data-combat-strip-target=sheet]", text: "Aria"
    assert_no_selector "section[data-turn-sheet]", visible: :all

    page.driver.browser.action.move_to_location(500, 300).click.perform
    assert_no_selector "section[data-combat-strip-target=sheet]"
  end

  test "a portrait of the strip opens its own quick sheet; Escape closes it, and only it" do
    open_room_as_game_master

    goblin_portrait = find("button[data-combat-strip-target=portrait][aria-label*=Gobelin]")
    goblin_portrait.click
    assert_selector "section[data-combat-strip-target=sheet]", text: "Gobelin"

    goblin_portrait.send_keys(:escape)
    assert_no_selector "section[data-combat-strip-target=sheet]"
    # The Escape that closed it never reached the room, which would have asked to leave the game
    assert_no_selector "dialog[open]"
  end

  test "« Tour suivant » moves the card on; « Fin du tour par tour » is behind the round pill" do
    open_room_as_game_master

    within("#game-room-turn-card") { click_on "Tour suivant" }
    assert_selector "#game-room-turn-card h2", text: "Gobelin"

    find("[data-strip-part=status-menu] summary").click
    assert_selector "[data-strip-part=status-menu] button", text: "Fin du tour par tour"
  end

  # The tab that passes the turn gets the same strip in its answer and in its stream: the second one changes nothing
  test "the same strip sent again leaves the page as it is: the menu of the round pill stays open" do
    open_room_as_game_master
    mark_the_strip
    TurnByTurns::StripSender.new(@game_table.reload).to_game_master
    assert_no_selector "#game-room-combat-strip[data-marked]"
    mark_the_strip
    find("[data-strip-part=status-menu] summary").click
    assert_selector "[data-strip-part=status-menu][open]"

    TurnByTurns::StripSender.new(@game_table.reload).to_game_master
    sleep 0.5

    assert_selector "#game-room-combat-strip[data-marked=yes] [data-strip-part=status-menu][open]"
  end

  test "when the turn passes, the card changes without a move and the one who has played shows at its place" do
    open_room_as_game_master
    note_the_animations

    within("#game-room-turn-card") { click_on "Tour suivant" }
    assert_selector "#game-room-turn-card h2", text: "Gobelin"

    animated = page.evaluate_script("window.animatedElements")
    assert_not_includes animated, "game-room-turn-card"
    assert_includes animated, "place of Aria"
  end

  private

  # Every element given an animation: by its id, a place of the strip by the name of its fighter
  def note_the_animations
    page.execute_script(<<~JS)
      window.animatedElements = []
      const animate = Element.prototype.animate
      Element.prototype.animate = function (...options) {
        const portrait = this.querySelector?.("[data-combat-strip-target=portrait]")
        window.animatedElements.push(portrait ? `place of ${portrait.dataset.fighterName}` : this.id)
        return animate.apply(this, options)
      }
    JS
  end

  # A mark on the strip in the page: gone once the server's strip has replaced it
  def mark_the_strip
    page.execute_script("document.getElementById('game-room-combat-strip').dataset.marked = 'yes'")
  end

  def open_room_as_game_master
    visit new_user_session_path
    fill_in "user_email", with: "maitre@example.com"
    fill_in "user_password", with: TEST_PASSWORD
    find("input[type=submit]").click
    assert_selector "#side-nav"
    visit game_table_path(@game_table)
    wait_for_controller("#game-room-combat-strip", "combat-strip")
  end
end
