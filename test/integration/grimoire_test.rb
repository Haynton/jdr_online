require "test_helper"

# The grimoire of the table, read by the game master from the bar of tools of the game room (decision of Anthony,
# 6 December: every spell of the table, as the cards of « Changer mes sorts », none to pick; GameTables::GrimoiresController)
class GrimoireTest < ActionDispatch::IntegrationTest
  FRAME_HEADERS = { "Turbo-Frame" => GameRoomHelper::SHEET_FRAME }.freeze

  setup do
    @game_master = User.create!(email: "maitre@example.com", username: "maitre", password: TEST_PASSWORD, locale: "fr")
    @game_table = GameTableCreator.new(user: @game_master, attributes: { name: "La Crypte" },
                                       sheet_template: EquipmentSpellsTemplateBuilder.create_template).call
    @game_table.update!(status: GameTable::READY_STATUS)
  end

  test "the bar of the game master opens the grimoire in the window of the room" do
    sign_in @game_master
    get game_table_path(@game_table)

    assert_select "#game-room-toolbar a[href=?][data-turbo-frame=?]", game_table_grimoire_path(@game_table),
                  GameRoomHelper::SHEET_FRAME, text: /Grimoire/
  end

  test "every spell of the table as a card, by level, none to pick, each read big" do
    sign_in @game_master
    get game_table_grimoire_path(@game_table), headers: FRAME_HEADERS

    assert_response :success
    assert_select "turbo-frame##{GameRoomHelper::SHEET_FRAME}" do
      assert_select "h2", text: "Grimoire"
      assert_select "button[data-spell-hand-target=partButton]", text: /Niveau 1/
      assert_select "li[data-spell-hand-target=card][data-name=?]", "Projectile magique"
      assert_select "input[type=checkbox]", count: 0
      assert_select "button[data-spell-card-dialog-target=opener]", minimum: 1
    end
  end

  test "a spell the table turned off is not in it" do
    @game_table.update!(disabled_catalog_keys: { "spell" => ["magic-missile"] })
    sign_in @game_master
    get game_table_grimoire_path(@game_table), headers: FRAME_HEADERS

    assert_select "li[data-name=?]", "Projectile magique", count: 0
  end

  test "a player gets a 404" do
    player = User.create!(email: "joueur@example.com", username: "joueur", password: TEST_PASSWORD, locale: "fr")
    @game_table.participations.create!(user: player, role: :player)
    sign_in player

    get game_table_grimoire_path(@game_table)
    assert_response :not_found
  end
end
