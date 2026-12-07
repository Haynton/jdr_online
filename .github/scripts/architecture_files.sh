#!/usr/bin/env bash
# Lists what a change touches in the architecture of the app (rule « Qui décide de l'architecture » of CLAUDE.md):
# a gem or a package, the database, the settings read at start-up, the real time, the registries, the CI and the
# hooks of Claude Code, and any new folder of models, services, helpers, JavaScript or lib/ (a new domain; a new
# folder of views or controllers comes with a feature). Prints one line per file or folder, nothing when the change
# keeps to the architecture as it is. Read by the job architecture_owner (.github/workflows/architecture.yml).
#
# Usage: .github/scripts/architecture_files.sh BASE_SHA HEAD_SHA
set -euo pipefail

base_sha="$1"
head_sha="$2"
merge_base=$(git merge-base "$base_sha" "$head_sha")

fixed_paths='^(Gemfile|Gemfile\.lock|Procfile|\.rubocop\.yml|db/schema\.rb|db/migrate/|config/importmap\.rb|config/database\.yml|config/cable\.yml|config/puma\.rb|config/initializers/|app/channels/|\.github/|\.claude/)'
javascript_registries='^app/javascript/[a-z_]+/index\.js$'

# A Ruby registry: a module of app/models whose list of bricks is its constant ALL (FieldTypes::ALL, MapFloors::ALL...),
# or a constant of app/models or app/services that lists classes of the app (RoomResync::SENDERS)
ruby_registry() {
  local path="$1"
  [[ "$path" =~ ^app/(models|services)/.+\.rb$ ]] || return 1
  registry_at "$head_sha" "$path" || registry_at "$merge_base" "$path"
}

registry_at() {
  local commit="$1"
  local path="$2"
  local file_text
  file_text=$(git show "$commit:$path" 2>/dev/null) || return 1
  if [[ "$path" =~ ^app/models/[a-z_]+\.rb$ ]] && grep -qE '^\s*ALL\s*=' <<< "$file_text"; then return 0; fi

  for class_file in $(listed_class_files <<< "$file_text"); do
    git cat-file -e "$commit:app/models/$class_file.rb" 2>/dev/null && return 0
    git cat-file -e "$commit:app/services/$class_file.rb" 2>/dev/null && return 0
  done
  return 1
}

# The file of the first class of each constant written as a list of classes: « SENDERS = [BoardMapChanger, ... »
# gives board_map_changer. A list of errors of Ruby (Timeout::Error) has no file in the app: no registry
listed_class_files() {
  perl -0777 -ne 'while (/^\s*[A-Z][A-Z0-9_]*\s*=\s*\[\s*((?:[A-Z][A-Za-z0-9]*::)*[A-Z][a-z][A-Za-z0-9]*)\b(?!::)/mg) {
    (my $class_file = $1) =~ s/::/\//g; $class_file =~ s/([a-z0-9])([A-Z])/$1_$2/g; print lc($class_file), "\n" }'
}

# A folder of a domain that did not exist before the change
new_folder_of() {
  local path="$1"
  local folder
  folder=$(dirname "$path")
  [[ "$folder" =~ ^(app/models|app/services|app/helpers|app/javascript|lib)/ ]] || return 1
  git cat-file -e "$merge_base:$folder" 2>/dev/null && return 1
  echo "$folder/"
}

changed_files=$(git diff --name-only "$merge_base" "$head_sha")
added_files=$(git diff --name-only --diff-filter=A "$merge_base" "$head_sha")

{
  for path in $changed_files; do
    if [[ "$path" =~ $fixed_paths ]]; then echo "$path"; continue; fi
    if [[ "$path" =~ $javascript_registries && "$path" != "app/javascript/controllers/index.js" ]]; then echo "$path"; continue; fi
    if ruby_registry "$path"; then echo "$path"; fi
  done
  for path in $added_files; do
    new_folder_of "$path" || true
  done
} | sort -u
