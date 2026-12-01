# How the names of a table are compared (decision of 1 December): without the case nor the accents, « Élise », « elise »
# and « ELISE » are the same name. Two player characters of a table never share one, and « MJ » / « GM » are kept for
# the game master (CharacterName): « /mp Élise » always finds one person (PrivateMessageCommand)
module PlayedName
  def self.key(name)
    I18n.transliterate(name.to_s).downcase.squish
  end

  # The name of the game master in every language of the application
  def self.game_master_names
    I18n.available_locales.map { |language| I18n.t("game_tables.roles.game_master", locale: language) }
  end

  def self.reserved?(name)
    game_master_names.map { |reserved| key(reserved) }.include?(key(name))
  end
end
