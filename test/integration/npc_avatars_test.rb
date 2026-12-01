require "test_helper"
require "turbo/broadcastable/test_helper"

class NpcAvatarsTest < ActionDispatch::IntegrationTest
  include Turbo::Broadcastable::TestHelper

  IN_THE_WINDOW = { "Turbo-Frame" => GameTables::NpcDialogHelper::NPC_FRAME }.freeze

  setup do
    @game_master = create_user("maitre")
    @player = create_user("joueur")
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template:,
                                    template_snapshot: sheet_template.snapshot)
    @game_table.participations.create!(user: @game_master, role: :game_master)
    @game_table.participations.create!(user: @player, role: :player)
    @goblin = @game_table.characters.create!(kind: :monster, name: "Gobelin", visible_to_players: false)
    tavern = @game_table.game_maps.create!(name: "Taverne", columns: 10, rows: 10,
                                           layout: MapTemplate::BLANK_LAYOUT.merge("floors" => { "3,4" => "room" }))
    BoardMapChanger.new(@game_table, tavern).call
    @token = tavern.board_tokens.create!(character: @goblin, column: 3, row: 4, hidden: false)
  end

  test "the window of a saved NPC offers a picture, its forms outside the form of the NPC" do
    sign_in @game_master

    get edit_game_table_npc_path(@game_table, @goblin), headers: IN_THE_WINDOW

    assert_select "form#npc-form #npc-avatar input[type=file][form=npc-avatar-form]"
    assert_select "form#npc-form form", count: 0
    assert_select "form#npc-avatar-form[action=?]", game_table_npc_avatar_path(@game_table, @goblin)
  end

  test "a new NPC takes its picture in its own form, sent with the rest when it is saved" do
    sign_in @game_master

    get new_game_table_npc_path(@game_table), headers: IN_THE_WINDOW

    assert_select "#npc-avatar", count: 0
    assert_select "#npc-form [data-avatar-cropper-keep-value=true] input[type=file][name='npc[avatar]']"
  end

  test "the game master gives a picture to an enemy, and its tokens show it to the players at once" do
    sign_in @game_master

    broadcasts = capture_turbo_stream_broadcasts(@game_table) do
      patch game_table_npc_avatar_path(@game_table, @goblin), params: { character: { avatar: picture("map.png") } },
                                                              as: :turbo_stream
    end

    assert_response :success
    assert_select "turbo-stream[action=replace][target=npc-avatar-body]"
    assert_predicate @goblin.reload.avatar, :attached?
    assert_includes broadcasts.to_s, rails_blob_path(@goblin.avatar, only_path: true)
  end

  test "a file that is not a picture is refused in the window" do
    sign_in @game_master

    patch game_table_npc_avatar_path(@game_table, @goblin), params: { character: { avatar: picture("notes.txt") } },
                                                            as: :turbo_stream

    assert_response :unprocessable_content
    assert_select "[role=alert]", text: "L'image doit être en PNG, JPEG ou WebP."
    assert_not_predicate @goblin.reload.avatar, :attached?
  end

  test "the picture of an NPC is removed" do
    @goblin.change_avatar(picture("map.png"))
    sign_in @game_master

    delete game_table_npc_avatar_path(@game_table, @goblin), as: :turbo_stream

    assert_response :success
    assert_not_predicate @goblin.reload.avatar, :attached?
  end

  test "a player may not give a picture to an NPC" do
    sign_in @player

    patch game_table_npc_avatar_path(@game_table, @goblin), params: { character: { avatar: picture("map.png") } },
                                                            as: :turbo_stream

    assert_response :not_found
    assert_not_predicate @goblin.reload.avatar, :attached?
  end

  test "a player character is not an NPC of the window" do
    participation = @game_table.participations.find_by!(user: @player)
    aria = participation.create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Aria")
    sign_in @game_master

    patch game_table_npc_avatar_path(@game_table, aria), params: { character: { avatar: picture("map.png") } },
                                                         as: :turbo_stream

    assert_response :not_found
  end

  private

  def picture(name)
    fixture_file_upload(name, name.end_with?(".png") ? "image/png" : "text/plain")
  end

  def create_user(username)
    User.create!(email: "#{username}@example.com", username: username, password: TEST_PASSWORD, locale: "fr")
  end
end
