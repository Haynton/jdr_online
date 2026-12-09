require "test_helper"
require "turbo/broadcastable/test_helper"

# A roll the game master asks from the game room (RollRequests): sent, rolled by the player or for them, closed
class RollRequestsTest < ActionDispatch::IntegrationTest
  include Turbo::Broadcastable::TestHelper

  ARCANA = { "key" => "arcana", "label" => "Arcanes", "type" => "bonus", "based_on" => "intelligence",
             "at_creation" => false, "section" => "Compétences" }.freeze

  setup do
    @game_master = create_user("maitre")
    @player = create_user("joueur")
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    sheet_template.character_fields["fields"] << ARCANA
    sheet_template.character_fields["dice_rolls"] = {
      "modes" => [{ "key" => "advantage", "label" => "Avantage", "dice" => 2, "keep" => "highest" }],
      "checks" => { "sides" => 20 }
    }
    sheet_template.save!
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template:,
                                    template_snapshot: sheet_template.snapshot)
    @game_master_participation = @game_table.participations.create!(user: @game_master, role: :game_master)
    @participation = @game_table.participations.create!(user: @player, role: :player)
    @participation.create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Aria",
                                     sheet: { "intelligence" => 16 })
  end

  test "the template offers its rollable fields by section, on the die of its checks" do
    choices = RollRequestChoices.new(@game_table)

    assert_equal 20, choices.sides
    assert_equal({ "Notes" => %w[intelligence], "Compétences" => %w[arcana] },
                 choices.groups.to_h { |group| [group.section, group.fields.pluck("key")] })
  end

  test "a field named after the one it rolls on shows that name alone, its whole label kept for screen readers" do
    sheet_template = @game_table.sheet_template
    sheet_template.character_fields["fields"] << { "key" => "intelligence_save", "label" => "Sauvegarde d'Intelligence",
                                                   "type" => "bonus", "based_on" => "intelligence",
                                                   "at_creation" => false, "section" => "Jets de sauvegarde" }
    sheet_template.save!
    @game_table.update!(template_snapshot: sheet_template.snapshot)
    sign_in @game_master

    get game_table_path(@game_table)

    assert_select "label:has(#roll-request-field-intelligence_save)" do
      assert_select "span[aria-hidden=true][title=?]", "Sauvegarde d'Intelligence", text: "Intelligence"
      assert_select "span.sr-only", text: "Sauvegarde d'Intelligence"
    end
    assert_select "label:has(#roll-request-field-arcana) span", text: "Arcanes"

    send_request(field_key: "intelligence_save")
    sign_in @player
    get game_table_path(@game_table)
    assert_select "#roll-request-title", text: "Sauvegarde d'Intelligence", message: "no « Intelligence » again under it"
  end

  test "the player's window says the ability a field rests on, under its name" do
    send_request(field_key: "arcana")
    sign_in @player

    get game_table_path(@game_table)

    assert_select "#roll-request-title span", text: "Intelligence"
  end

  test "the player's window says the damage at stake, as the game master's tracker does" do
    send_request(sides: 20, count: 1, difficulty: 17, damage: "16d6 feu", half_on_success: true)
    sign_in @player

    get game_table_path(@game_table)

    assert_select "##{RollRequestsHelper::PROMPT_ID} p", text: "16d6 feu, moitié sur une réussite"
  end

  test "without the die of the checks, the game master asks free dice only" do
    sheet_template = @game_table.sheet_template
    sheet_template.character_fields["dice_rolls"].delete("checks")
    sheet_template.save!

    assert_empty RollRequestChoices.new(@game_table).groups
  end

  test "the game master asks: the window opens on the player's stream, the follow-up on theirs, a line in the feed" do
    sign_in @game_master

    own_stream = capture_turbo_stream_broadcasts([@game_table, @participation]) do
      ask(field_key: "arcana", difficulty: "15")
    end

    prompt = own_stream.find { |stream| stream["target"] == RollRequestsHelper::PROMPT_ID }
    assert prompt.at_css("dialog[data-controller=roll-request-prompt]")
    assert_includes prompt.text, "Arcanes"
    assert_includes prompt.text, "DD gardé par le MJ"
    assert_not_includes prompt.text, "15", "the difficulty stays with the game master"
    request = @game_table.roll_requests.last
    assert_equal [@participation], request.answers.map(&:participation)
    assert_equal "roll_asked", @game_table.chat_messages.last.event_key
  end

  test "only the game master asks" do
    sign_in @player

    ask(field_key: "arcana")

    assert_response :not_found
    assert_empty @game_table.roll_requests
  end

  test "a field the template does not offer, a draft or nobody is refused" do
    sign_in @game_master

    ask(field_key: "notes")
    assert_response :unprocessable_content

    ask(field_key: "arcana", participation_ids: [])
    assert_response :unprocessable_content
    assert_empty @game_table.roll_requests
  end

  test "the server rolls the die, plus the modifier of the field and the bonus the game master gave" do
    request = send_request(field_key: "arcana", bonus: "2")
    answer = request.answers.first

    RollRequests::AnswerRoller.new(@participation, answer, random: Random.new(7)).call

    die = Random.new(7).rand(1..20)
    assert_equal die + 3 + 2, answer.reload.total, "Intelligence 16 gives +3"
    assert_equal "1d20+5", answer.notation
    assert_equal "roll_answered", @game_table.chat_messages.last.event_key
  end

  test "with advantage the server rolls two dice and keeps the best" do
    request = send_request(field_key: "intelligence", mode_key: "advantage")
    answer = request.answers.first

    RollRequests::AnswerRoller.new(@participation, answer, random: Random.new(3)).call

    assert_equal 2, answer.reload.dice.size
    assert_equal answer.dice.max + 3, answer.total
    assert_equal "1d20+3 (Avantage)", answer.notation
  end

  test "the player rolls from the room, once; another player's roll is not theirs" do
    request = send_request(field_key: "arcana")
    sign_in @player

    patch game_table_roll_request_answer_path(@game_table, request.answers.first), as: :turbo_stream
    assert_response :success
    assert request.answers.first.reload.rolled?

    patch game_table_roll_request_answer_path(@game_table, request.answers.first), as: :turbo_stream
    assert_response :unprocessable_content

    other = create_user("autre")
    other_participation = @game_table.participations.create!(user: other, role: :player)
    sign_in other
    patch game_table_roll_request_answer_path(@game_table, request.answers.first), as: :turbo_stream
    assert_response :not_found
    assert_empty other_participation.roll_request_answers
  end

  test "dice typed by hand only where the table allows them" do
    request = send_request(field_key: "arcana")
    sign_in @player

    patch game_table_roll_request_answer_path(@game_table, request.answers.first),
          params: { roll_request_answer: { faces: ["12"] } }, as: :turbo_stream
    assert_response :unprocessable_content

    @game_table.update!(manual_dice_rolls: true)
    patch game_table_roll_request_answer_path(@game_table, request.answers.first),
          params: { roll_request_answer: { faces: ["12"] } }, as: :turbo_stream
    assert_equal 15, request.answers.first.reload.total
  end

  test "a secret roll: the server rolls at once, never asked of the player, the result for the game master alone" do
    own_stream = capture_turbo_stream_broadcasts([@game_table, @participation]) do
      @request = send_request(field_key: "arcana", result_seen_by: "game_master")
    end

    assert @request.answers.first.reload.rolled?
    assert @game_table.chat_messages.last.game_master_only?
    assert_not @game_table.chat_messages.exists?(event_key: "roll_asked")
    prompt = own_stream.find { |stream| stream["target"] == RollRequestsHelper::PROMPT_ID }
    assert_not_includes prompt.text, "Total"
    assert_not_includes prompt.to_html, "dice-roll-animation"
  end

  test "a secret roll asked from the window: its dice roll on the page of the game master" do
    sign_in @game_master
    post game_table_roll_requests_path(@game_table), as: :turbo_stream,
                                                     params: { roll_request: { participation_ids: [@participation.id],
                                                                               field_key: "arcana",
                                                                               result_seen_by: "game_master" } }

    assert_select "turbo-stream[target=#{DiceRollCardsHelper::STAGE_ID}] [data-controller='dice-roll-animation']"
  end

  test "a result shown to the player: the dice of the project roll in their window, on the faces of the server" do
    request = send_request(field_key: "arcana")
    sign_in @player

    own_stream = capture_turbo_stream_broadcasts([@game_table, @participation]) do
      patch game_table_roll_request_answer_path(@game_table, request.answers.first), as: :turbo_stream
    end

    answer = request.answers.first.reload
    prompt = own_stream.find { |stream| stream["target"] == RollRequestsHelper::PROMPT_ID }
    card = prompt.at_css("[data-controller='dice-roll-animation']")
    assert card
    assert_equal answer.dice.size, card.css("[data-dice-roll-animation-target=die]").size
    assert_includes prompt.text, "Total : #{answer.total}."
  end

  test "a result between the player and the game master: a private line between them" do
    request = send_request(field_key: "arcana", result_seen_by: "roller")

    RollRequests::AnswerRoller.new(@participation, request.answers.first).call

    line = @game_table.chat_messages.last
    assert line.private?
    assert_equal [@player, @game_master], [line.user, line.recipient]
    assert_includes ChatMessage.feed_of(@game_table, reader: @player), line
    other = create_user("autre")
    assert_not_includes ChatMessage.feed_of(@game_table, reader: other), line
  end

  test "the game master rolls for the players who wait" do
    request = send_request(field_key: "arcana")
    sign_in @game_master

    patch game_table_roll_request_path(@game_table, request), as: :turbo_stream

    assert request.answers.first.reload.rolled?
  end

  test "the window waits in the room until the player rolls, and goes when the game master closes the request" do
    request = send_request(field_key: "arcana")

    sign_in @player
    get game_table_path(@game_table)
    assert_select "##{RollRequestsHelper::PROMPT_ID} dialog", count: 1

    sign_in @game_master
    get game_table_path(@game_table)
    assert_select "##{RollRequestsHelper::TRACKER_ID} section", count: 1
    assert_select "##{RollRequestDialogHelper::DIALOG_ID}", count: 1
    delete game_table_roll_request_path(@game_table, request), as: :turbo_stream
    assert request.reload.closed?

    sign_in @player
    get game_table_path(@game_table)
    assert_select "##{RollRequestsHelper::PROMPT_ID} dialog", count: 0
  end

  test "the game master asks from his dock, also while the turns run, and one player from their quick sheet" do
    dock = "#game-room-combat-strip [data-strip-part=dock] [data-roll-request-opener]:not([data-participation-id])"
    sign_in @game_master
    get game_table_path(@game_table)
    assert_select dock, count: 1
    assert_select "#game-room-combat-strip li [data-roll-request-opener]", count: 0

    get game_table_character_sheet_path(@game_table, @participation.character),
        headers: { "Turbo-Frame" => GameRoomHelper::SHEET_FRAME }
    assert_select "[data-roll-request-opener][data-participation-id='#{@participation.id}']", count: 1

    @game_table.create_turn_by_turn!(status: :preparing)
    get game_table_path(@game_table)
    assert_select dock, count: 0

    @game_table.turn_by_turn.update!(status: :running)
    get game_table_path(@game_table)
    # Without a fighter whose turn it is, no card of the turn: the dock stays, with « Tour suivant »
    assert_select "[data-strip-part=dock] [data-roll-request-opener]", count: 1

    sign_in @player
    get game_table_path(@game_table)
    assert_select "[data-roll-request-opener]", count: 0
  end

  test "a new request closes the one before" do
    first = send_request(field_key: "arcana")
    second = send_request(field_key: "intelligence")

    assert first.reload.closed?
    assert_not second.closed?
    assert_equal second.answers.first, RollRequestAnswer.awaited_by(@participation)
  end

  test "a request closed after another opened keeps the follow-up of the open one for the game master" do
    first = send_request(field_key: "arcana")
    second = send_request(field_key: "intelligence")
    game_master_stream = capture_turbo_stream_broadcasts([@game_table, GameTableChannel::GAME_MASTER_AUDIENCE]) do
      RollRequests::Screens.new(@game_table).show(first.reload)
    end

    tracker = game_master_stream.find { |stream| stream["target"] == RollRequestsHelper::TRACKER_ID }
    assert_includes tracker.to_html, RollRequests::RequestLabel.new(second).text
  end

  test "free dice: the dice asked, plus the bonus" do
    request = send_request(sides: "6", count: "2", bonus: "1")

    RollRequests::AnswerRoller.new(@participation, request.answers.first, random: Random.new(5)).call

    answer = request.answers.first.reload
    assert_equal 2, answer.dice.size
    assert_equal answer.dice.sum + 1, answer.total
    assert_equal "free_dice_answered", @game_table.chat_messages.last.event_key
  end

  private

  def create_user(username)
    User.create!(email: "#{username}@example.com", username:, password: TEST_PASSWORD, locale: "fr")
  end

  def ask(**asked)
    asked = { participation_ids: [@participation.id] }.merge(asked)
    post game_table_roll_requests_path(@game_table), params: { roll_request: asked }, as: :turbo_stream
  end

  def send_request(**asked)
    RollRequests::Sender.new(@game_master_participation, { participation_ids: [@participation.id] }.merge(asked)).call
  end
end
