#!/usr/bin/env ruby
# Hook Claude Code (PreToolUse, Edit|Write|MultiEdit; .claude/settings.json): before a file of the application is
# changed, its name is looked up in docs/historique.md, and the sections of the branches that mention it are given to
# Claude. Rule of CLAUDE.md: a decision (« décision », « écarté », « ne pas revenir à ») is sometimes written only
# there. Once per file and per session; never blocks a change (any problem: nothing is said).
require "json"
require "tmpdir"

PROJECT_ROOT = File.expand_path("../..", __dir__)
HISTORY_FILE = File.join(PROJECT_ROOT, "docs/historique.md")
WATCHED_FOLDERS = %w[app/ lib/ config/].freeze
SECTION_START = /\AFait(,| dans )/
MAX_SECTIONS = 4
MAX_LINES_PER_SECTION = 3
MAX_LINE_LENGTH = 400

def relative_path(file_path)
  path = File.expand_path(file_path.to_s, PROJECT_ROOT)
  path.delete_prefix("#{PROJECT_ROOT}/") if path.start_with?("#{PROJECT_ROOT}/")
end

# The file name, its class name, and for a view its path under app/views without the extension (game_rooms/_board)
def names_to_look_for(path)
  base = File.basename(path).sub(/\..*\z/, "")
  names = [base.delete_prefix("_")]
  names << base.delete_prefix("_").split("_").map(&:capitalize).join if path.end_with?(".rb")
  names << path.delete_prefix("app/views/").sub(/\..*\z/, "") if path.start_with?("app/views/")
  names.select { |name| name.length >= 4 }.uniq
end

def sections_of_history
  File.read(HISTORY_FILE, encoding: "UTF-8").split("\n").slice_before { |line| line.match?(SECTION_START) }
      .select { |lines| lines.first.match?(SECTION_START) }
end

def matching_sections(names)
  sections_of_history.filter_map do |title, *lines|
    found = lines.select { |line| names.any? { |name| line.include?(name) } }
    next if found.empty?

    shortened = found.first(MAX_LINES_PER_SECTION).map { |line| line[0, MAX_LINE_LENGTH] }
    "#{title[0, 160]}\n#{shortened.join("\n")}"
  end.last(MAX_SECTIONS)
end

def already_told?(session_id, path)
  seen_file = File.join(Dir.tmpdir, "claude-history-lookup-#{session_id.to_s.gsub(/[^\w-]/, '')}.txt")
  seen = File.exist?(seen_file) ? File.read(seen_file).split("\n") : []
  return true if seen.include?(path)

  File.write(seen_file, "#{path}\n", mode: "a")
  false
end

begin
  input = JSON.parse($stdin.read)
  path = relative_path(input.dig("tool_input", "file_path"))
  exit 0 unless path && WATCHED_FOLDERS.any? { |folder| path.start_with?(folder) } && File.exist?(HISTORY_FILE)

  sections = matching_sections(names_to_look_for(path))
  exit 0 if sections.empty? || already_told?(input["session_id"], path)

  context = "docs/historique.md parle de #{path} (les sections les plus récentes, extraits). " \
            "Lire la section entière avant de changer une décision :\n\n#{sections.join("\n\n")}"
  puts JSON.generate(hookSpecificOutput: { hookEventName: "PreToolUse", additionalContext: context })
rescue StandardError
  exit 0
end
