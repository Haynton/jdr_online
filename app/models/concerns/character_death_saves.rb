# The death saving throws of a player's character (decision of 26 November), as its template declares them
# (character_fields.death_saves, SheetTemplates::DeathSavesCheck): at 0 hit points, a roll each turn, by its player or
# the game master; the roll that succeeds and above, a success, below a failure; critical_failure counts as two
# failures, critical_success gives back 1 hit point. needed successes: stable; needed failures: dead. A hit taken at 0
# hit points is a failure, and with massive_damage, what is left of a hit after 0 that reaches the maximum of the hit
# points kills at once. Hit points again above 0 (a heal, a rest), the successes and the failures go. They are kept in
# two number fields of the sheet (successes_from, failures_from). Its condition (condition: unconscious) is put as it
# falls to 0 hit points and taken off as they come back above 0
module CharacterDeathSaves
  extend ActiveSupport::Concern

  included do
    before_save :clear_death_saves, if: :death_saves_to_clear?
    before_save :follow_the_fall_condition, if: :will_save_change_to_sheet?
  end

  def death_saves_settings
    game_table&.death_saves if pc?
  end

  def death_save_successes
    death_save_count("successes_from")
  end

  def death_save_failures
    death_save_count("failures_from")
  end

  def death_saves_needed
    death_saves_settings["needed"].to_i
  end

  def at_zero_hit_points?
    hit_points.present? && hit_points["current"].zero?
  end

  def dead?
    dead_by?(sheet)
  end

  def stable?
    death_saves_settings.present? && at_zero_hit_points? && !dead? && death_save_successes >= death_saves_needed
  end

  def dying?
    death_saves_settings.present? && at_zero_hit_points? && !dead? && !stable?
  end

  # What the roll does: :revived (1 hit point back), :critical_failure (two failures), :success or :failure
  def take_death_save(roll)
    settings = death_saves_settings
    return revive if settings["critical_success"] && roll >= settings["critical_success"]
    return add_death_save("failures_from", 2) && :critical_failure if critical_failure?(settings, roll)
    return add_death_save("successes_from", 1) && :success if roll >= settings["success_from"].to_i

    add_death_save("failures_from", 1) && :failure
  end

  # The successes and failures a heal from 0 clears, kept on the line of the heal; nil above 0 or with none
  def death_saves_cleared_by_healing
    return unless death_saves_settings && at_zero_hit_points?

    counts = { "successes" => death_save_successes, "failures" => death_save_failures }
    counts if counts.values.any?(&:positive?)
  end

  # A heal undone back to 0: the death saving throws it cleared come back
  def put_back_death_saves(counts)
    return unless counts && death_saves_settings && at_zero_hit_points?

    { "successes_from" => counts["successes"], "failures_from" => counts["failures"] }.each do |parameter, count|
      add_death_save(parameter, count.to_i) if count.to_i.positive?
    end
  end

  # A critical hit taken at 0 counts critical_hit_failures (two) in place of the one follow_death_saves counted
  def follow_a_critical_hit_at_zero
    more = death_saves_settings&.dig("critical_hit_failures").to_i - 1
    add_death_save("failures_from", more) if more.positive? && at_zero_hit_points? && !dead?
  end

  private

  def dead_by?(sheet_values)
    settings = death_saves_settings
    settings.present? && sheet_values.to_h[settings["failures_from"]].to_i >= settings["needed"].to_i
  end

  def death_save_count(parameter)
    sheet.to_h[death_saves_settings[parameter]].to_i
  end

  def critical_failure?(settings, roll)
    settings["critical_failure"] && roll <= settings["critical_failure"]
  end

  def add_death_save(parameter, count)
    total = [death_save_count(parameter) + count, death_saves_needed].min
    self.sheet = sheet.to_h.merge(death_saves_settings[parameter] => total)
  end

  def revive
    self.sheet = sheet.to_h.merge(hit_points_field["key"] => hit_points.merge("current" => 1))
    clear_death_saves
    :revived
  end

  # Called by CharacterVitals#change_hit_points with the hit points before the hit and the loss left once the temporary
  # ones took their part: at 0 already, a failure; past 0, what is left of the hit kills when it reaches the maximum
  def follow_death_saves(previous_hit_points, delta)
    return unless death_saves_settings && delta.negative? && at_zero_hit_points?

    if killed_at_once?(previous_hit_points, -delta)
      add_death_save("failures_from", death_saves_needed)
    elsif previous_hit_points.zero?
      add_death_save("failures_from", 1)
    end
  end

  def killed_at_once?(previous_hit_points, damage)
    death_saves_settings["massive_damage"] && damage - previous_hit_points >= hit_points["max"]
  end

  def follow_the_fall_condition
    key = death_saves_settings&.dig("condition")
    return if key.nil? || hit_points.nil? || at_zero_hit_points? == down_before_this_save?

    at_zero_hit_points? ? add_condition(key) : remove_condition(key)
  end

  def down_before_this_save?
    sheet_in_database.to_h.dig(hit_points_field["key"], "current")&.zero? || false
  end

  def death_saves_to_clear?
    death_saves_settings.present? && hit_points.present? && hit_points["current"].positive? &&
      (death_save_successes.positive? || death_save_failures.positive?)
  end

  def clear_death_saves
    self.sheet = sheet.to_h.except(death_saves_settings["successes_from"], death_saves_settings["failures_from"])
  end
end
