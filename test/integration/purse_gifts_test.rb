require "test_helper"
require "turbo/broadcastable/test_helper"

# A player gives coins of their purse to characters within reach (decision of Anthony, 6 December): that much to each,
# all or nothing, said in the chat; never more than the purse holds, never to themself nor to someone out of reach
class PurseGiftsTest < ActionDispatch::IntegrationTest
  include Turbo::Broadcastable::TestHelper
  include HandOverBoard

  SILVER = { "key" => "silver", "label" => "Pièces d'argent", "abbreviation" => "pa", "type" => "number", "min" => 0,
             "max" => 100, "at_creation" => false, "currency" => true, "coin_metal" => "silver",
             "section" => "Notes" }.freeze

  setup do
    sheet_template = EquipmentSpellsTemplateBuilder.create_template(extra_fields: [SILVER])
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template: sheet_template,
                                    template_snapshot: sheet_template.snapshot)
    @game_master = create_user("maitre")
    @game_table.participations.create!(user: @game_master, role: :game_master)
    @player = create_user("joueur")
    @aria = create_character(@player, "Aria", silver: 20)
    @borin = create_character(create_user("autre"), "Borin")
    @cyra = create_character(create_user("troisieme"), "Cyra")
    @tokens = place_on_a_board(@aria => [1, 1], @borin => [2, 1], @cyra => [0, 2])
  end

  test "the purse offers « Donner » to the other players, its coins struck in their metal" do
    sign_in @player
    get game_table_path(@game_table)

    assert_select "#character-#{@aria.id}-purse .bg-coin-silver", text: /pa/
    assert_select "form[action=?] dialog button[formaction=?]", game_table_purse_path(@game_table),
                  gift_game_table_purse_path(@game_table)
    assert_select "dialog input[name='character_ids[]'][value=?]", @borin.id.to_s
    assert_select "dialog input[name='character_ids[]'][value=?]", @aria.id.to_s, count: 0
  end

  test "a player gives that much to each player ticked, said in the chat, the purses sent to the table" do
    sign_in @player
    broadcasts = capture_turbo_stream_broadcasts(@game_table) do
      # The giver and the receivers under a lock: two gifts at once never spend the same coins twice
      assert_queries_match(/FOR UPDATE/, count: 3) { give(5, @borin, @cyra) }
    end

    assert_response :ok
    assert_equal [10, 5, 5], [@aria, @borin, @cyra].map { |character| character.reload.sheet["silver"] }
    assert_equal({ "giver" => "Aria", "count" => 5, "coin" => "pa", "receiver" => "Cyra" }, ChatMessage.last.event_params)
    assert(broadcasts.any? { |element| element["targets"] == "#character-#{@aria.id}-purse" })
    assert(broadcasts.any? { |element| element["targets"] == "#character-#{@borin.id}-purse" })
  end

  test "nothing is given when the purse cannot pay every one, nor without a player ticked" do
    sign_in @player
    give(11, @borin, @cyra)
    assert_response :unprocessable_content
    assert_select "#game-room-purse-error", text: "Il n'y a que 20 pa dans la bourse."

    give(5)
    assert_select "#game-room-purse-error", text: "Choisissez au moins un personnage."
    assert_equal [20, 0, 0], [@aria, @borin, @cyra].map { |character| character.reload.sheet["silver"].to_i }
  end

  test "nobody gives to themself, to an unknown character nor out of reach; the game master has no purse to give" do
    sign_in @player
    give(5, @aria)
    assert_select "#game-room-purse-error", text: /n'est plus à portée/
    patch gift_game_table_purse_path(@game_table),
          params: { coin: "silver", amount: 5, character_ids: [Character.maximum(:id) + 1] }, as: :turbo_stream
    assert_response :unprocessable_content

    @tokens[@cyra].update!(column: 5, row: 5)
    give(5, @borin, @cyra)
    assert_select "#game-room-purse-error", text: /n'est plus à portée/
    assert_equal [20, 0, 0], [@aria, @borin, @cyra].map { |character| character.reload.sheet["silver"].to_i }

    sign_in @game_master
    give(5, @borin)
    assert_response :not_found
    assert_equal [20, 0], [@aria, @borin].map { |character| character.reload.sheet["silver"].to_i }
  end

  test "« Donner » lists who is within reach, asked again each time it opens; nobody, it says how to get closer" do
    sign_in @player
    @tokens[@cyra].update!(column: 5, row: 5)
    get game_table_hand_over_receivers_path(@game_table, kind: "coins")
    assert_select "turbo-frame#hand-over-receivers-coins input[name='character_ids[]'][value=?]", @borin.id.to_s
    assert_select "turbo-frame#hand-over-receivers-coins input[value=?]", @cyra.id.to_s, count: 0

    @tokens[@borin].update!(column: 7, row: 7)
    get game_table_hand_over_receivers_path(@game_table, kind: "coins")
    assert_select "turbo-frame#hand-over-receivers-coins p", text: /Personne à portée/

    sign_in @game_master
    get game_table_hand_over_receivers_path(@game_table, kind: "coins")
    assert_response :not_found
  end

  private

  def give(amount, *receivers)
    patch gift_game_table_purse_path(@game_table),
          params: { coin: "silver", amount: amount, character_ids: receivers.map(&:id) }, as: :turbo_stream
  end

  def create_user(username)
    User.create!(email: "#{username}@example.com", username: username, password: TEST_PASSWORD, locale: "fr")
  end

  def create_character(user, name, silver: 0)
    participation = @game_table.participations.create!(user: user, role: :player)
    participation.create_character!(game_table: @game_table, kind: :pc, status: :complete, name: name,
                                    sheet: { "class" => "Mage", "silver" => silver })
  end
end
