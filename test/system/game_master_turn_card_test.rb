require "application_system_test_case"

# The game master's card while the turns run, and the window of the actions of a fighter above it (mockup
# turn-bottom.html): the card of the creature that plays opens by itself; while a player plays,
# « Faire réagir » lights the creatures, and the token or the portrait picked opens its window. « Tour suivant » passes
# the turn, the portraits keeping their place; « Fin du tour par tour » ends the turns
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

  test "the portrait of the player who plays, picked: their window of actions; its picture opens their sheet" do
    open_room_as_game_master
    pick_the_player_who_plays

    within("##{ActionWindowsHelper::DIALOG_ID}") do
      assert_selector "h2", text: /Aria/
      find("a[aria-label='Fiche de Aria']", match: :first).click
    end
    assert_selector "dialog#character-sheet-dialog[open] #character-sheet-dialog-title", text: "Aria"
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

  test "while a player plays, « Faire réagir » lights the creatures; the token picked opens its window of actions" do
    open_room_as_game_master
    click_on "Faire réagir"

    assert_selector "[data-act-window-target=hint]", text: "Choisissez la créature qui réagit"
    assert_selector "[data-aim-marks] circle", count: 1
    assert_selector "[data-aim-marks] animate", count: 1, visible: :all
    find("[data-board-token-id='#{@goblin_token.id}']").click

    assert_selector "##{ActionWindowsHelper::DIALOG_ID}[open] h2", text: /Gobelin/
    assert_no_selector "dialog#npc-dialog[open]"
    assert_no_selector "[data-act-window-target=hint]"
    assert_no_selector "[data-aim-marks]", visible: :all
  end

  test "Escape or « Agir » again leaves the choice of the creature that reacts" do
    open_room_as_game_master
    click_on "Faire réagir"
    assert_selector "[data-act-window-target=hint]"

    find("body").send_keys(:escape)
    assert_no_selector "[data-act-window-target=hint]"
    assert_no_selector "[data-aim-marks]", visible: :all

    click_on "Faire réagir"
    assert_selector "[data-aim-marks] circle", count: 1
    click_on "Faire réagir"
    assert_no_selector "[data-aim-marks]", visible: :all
  end

  test "the card of the creature that plays opens by itself and follows the turn; « Fin du tour par tour » ends the turns" do
    open_room_as_game_master
    within("##{ActionWindowsHelper::DOCK_ID}") { click_on "Tour suivant" }
    assert_selector "##{ActionWindowsHelper::DIALOG_ID}[open] h2", text: /Gobelin/
    assert_no_selector "##{ActionWindowsHelper::DOCK_ID} button", text: "Faire réagir"

    # Closed, it stays so; its portrait in the order opens it again
    find("##{ActionWindowsHelper::DIALOG_ID}").send_keys(:escape)
    assert_no_selector "##{ActionWindowsHelper::DIALOG_ID}[open]"
    find("button[data-combat-strip-target=portrait][data-fighter-name=Gobelin]").click
    assert_selector "##{ActionWindowsHelper::DIALOG_ID}[open] h2", text: /Gobelin/

    # Aria plays again: the window of the creature that played closes, « Faire réagir » picks the one that reacts
    within("##{ActionWindowsHelper::DOCK_ID}") { click_on "Tour suivant" }
    assert_no_selector "##{ActionWindowsHelper::DIALOG_ID}[open]"
    assert_selector "##{ActionWindowsHelper::DOCK_ID} button", text: "Faire réagir"

    # The turns end while the card of the creature is open: it closes with them
    within("##{ActionWindowsHelper::DOCK_ID}") { click_on "Tour suivant" }
    assert_selector "##{ActionWindowsHelper::DIALOG_ID}[open] h2", text: /Gobelin/
    within("##{ActionWindowsHelper::DOCK_ID}") { click_on "Fin du tour par tour" }
    within("#confirm-dialog[open]") { click_on "Fin du tour par tour" }
    assert_no_selector "##{ActionWindowsHelper::DOCK_ID}"
    assert_no_selector "##{ActionWindowsHelper::DIALOG_ID}[open]"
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
    note_the_animations

    within("##{ActionWindowsHelper::DOCK_ID}") { click_on "Tour suivant" }
    assert_no_selector "##{ActionWindowsHelper::DOCK_ID} button", text: "Faire réagir"

    assert_empty page.evaluate_script("window.animatedElements")
    assert_selector "button[data-combat-strip-target=portrait][data-fighter-name=Gobelin][data-current]"
    assert_no_selector "button[data-combat-strip-target=portrait][data-fighter-name=Aria][data-current]"
  end

  private

  # Aria plays: « Faire réagir » lights the creatures, and her portrait opens her window of actions, not her sheet
  def pick_the_player_who_plays
    wait_for_controller("[data-controller~=act-window]", "act-window")
    click_on "Faire réagir"
    find("button[data-combat-strip-target=portrait][data-fighter-name=Aria]").click
    assert_selector "##{ActionWindowsHelper::DIALOG_ID}[open] h2", text: /Aria/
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
