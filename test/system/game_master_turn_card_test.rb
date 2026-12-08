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
    @goblin_token = tavern.board_tokens.create!(character: goblin, column: 7, row: 7, hidden: false)
    TurnByTurns::Starter.new(@game_table.reload, with_initiative: false).call
    TurnByTurns::Ready.new(@game_table.reload).call
  end

  test "the card of the one whose turn it is; its picture opens the window of the character, no quick sheet" do
    open_room_as_game_master
    open_the_card

    within("#game-room-turn-card") do
      assert_selector "h2", text: "Aria"
      find("button[aria-label='Fiche de Aria']").click
    end
    assert_selector "dialog#character-sheet-dialog[open] #character-sheet-dialog-title", text: "Aria"
    assert_no_selector "section[data-combat-strip-target=sheet]", visible: :all
  end

  test "the portrait of a creature opens its window on « En jeu »; Escape closes it, and only it" do
    open_room_as_game_master

    find("button[data-combat-strip-target=portrait][aria-label*=Gobelin]").click
    assert_selector "dialog#npc-dialog[open] #npc-dialog-title", text: "Gobelin"
    assert_selector "#npc-window-tab-in_play[aria-selected=true]"

    find("dialog#npc-dialog").send_keys(:escape)
    assert_no_selector "dialog#npc-dialog[open]"
    # The Escape that closed it never reached the room, which would have asked to leave the game
    assert_no_selector "dialog[open]"
  end

  test "while a player plays, « Agir » lights the creatures; the token picked opens its window" do
    open_room_as_game_master
    click_on "Agir"

    assert_selector "[data-act-window-target=hint]", text: "Choisissez la créature qui réagit"
    assert_selector "[data-aim-marks] circle", count: 2
    assert_selector "[data-aim-marks] animate", count: 2, visible: :all
    find("[data-board-token-id='#{@goblin_token.id}']").click

    assert_selector "dialog#npc-dialog[open] #npc-dialog-title", text: "Gobelin"
    assert_no_selector "[data-act-window-target=hint]"
    assert_no_selector "[data-aim-marks]", visible: :all
    assert_no_selector "#game-room-act-window:not([hidden])"
  end

  test "Escape or « Agir » again leaves the choice of the creature that reacts" do
    open_room_as_game_master
    click_on "Agir"
    assert_selector "[data-act-window-target=hint]"

    find("body").send_keys(:escape)
    assert_no_selector "[data-act-window-target=hint]"
    assert_no_selector "[data-aim-marks]", visible: :all

    click_on "Agir"
    assert_selector "[data-aim-marks] circle", count: 2
    click_on "Agir"
    assert_no_selector "[data-aim-marks]", visible: :all
  end

  test "« Tour suivant » moves the card on; the round pill ends the turns" do
    open_room_as_game_master
    open_the_card

    within("[data-controller~=act-window]") { click_on "Tour suivant" }
    # The window of « Agir » never closes by itself: it shows the one who plays next
    assert_selector "#game-room-turn-card h2", text: "Gobelin"

    find("button[data-strip-part=status]").click
    within("dialog[open]") { click_on "Fin du tour par tour" }
    assert_no_selector "#game-room-turn-card"
    assert_nil @game_table.reload.turn_by_turn
  end

  # The tab that passes the turn gets the same strip in its answer and in its stream: the second one changes nothing
  test "the same strip sent again leaves the page as it is" do
    open_room_as_game_master
    mark_the_strip
    TurnByTurns::StripSender.new(@game_table.reload).to_game_master
    assert_no_selector "#game-room-combat-strip[data-marked]"
    mark_the_strip

    TurnByTurns::StripSender.new(@game_table.reload).to_game_master
    sleep 0.5

    assert_selector "#game-room-combat-strip[data-marked=yes]"
  end

  # The round is in the dock (decision of Anthony, 8 December): the portraits of the game master keep their place, the
  # one who plays only lifted
  test "when the turn passes, neither the card nor the portraits move; the portrait lifted changes" do
    open_room_as_game_master
    open_the_card
    note_the_animations

    within("[data-controller~=act-window]") { click_on "Tour suivant" }
    assert_selector "#game-room-turn-card h2", text: "Gobelin"

    assert_empty page.evaluate_script("window.animatedElements")
    assert_selector "button[data-combat-strip-target=portrait][data-fighter-name=Gobelin][data-current]"
    assert_no_selector "button[data-combat-strip-target=portrait][data-fighter-name=Aria][data-current]"
  end

  private

  # Aria plays: « Agir » lights the creatures, and her portrait opens her card above the buttons of the game master
  def open_the_card
    wait_for_controller("[data-controller~=act-window]", "act-window")
    click_on "Agir"
    find("button[data-combat-strip-target=portrait][data-fighter-name=Aria]").click
    assert_selector "#game-room-act-window:not([hidden]) #game-room-turn-card"
    assert_no_selector "dialog#character-sheet-dialog[open]"
  end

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
