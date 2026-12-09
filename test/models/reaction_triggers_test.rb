require "test_helper"

# Each trigger of a reaction (ReactionTriggers) has the line of the feed that raises it, its text, and the title of the
# window of the player in both languages
class ReactionTriggersTest < ActiveSupport::TestCase
  test "every trigger has its line of the feed, and the window of the player its title, in French and in English" do
    ReactionTriggers.all.each do |trigger|
      assert_includes ChatMessage::EVENT_KEYS, trigger.event_key
      assert ChatEventTextsHelper::CHAT_EVENT_TEXTS.key?(trigger.event_key), trigger.event_key
      %i[fr en].each do |locale|
        assert I18n.exists?(ReactionPromptsHelper::TITLE_KEYS.fetch(trigger.key), locale), "#{trigger.key} #{locale}"
        detail = ReactionPromptsHelper::DETAIL_KEYS[trigger.key]
        assert I18n.exists?(detail, locale), "#{detail} #{locale}" if detail
      end
    end
  end

  test "a critical hit raises no trigger: no reaction makes it miss" do
    hit = ChatMessage.new(event_key: "creature_attack_hit", event_params: {})
    critical = ChatMessage.new(event_key: "creature_attack_hit", event_params: { "critical" => true })

    assert_equal "hit", ReactionTriggers.raised_by(hit)&.key
    assert_nil ReactionTriggers.raised_by(critical)
  end
end
