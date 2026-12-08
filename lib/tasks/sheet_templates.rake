namespace :sheet_templates do
  # bin/rails sheet_templates:load, or on Heroku: heroku run bin/rails sheet_templates:load -a fumble-quest
  desc "Create or update the predefined templates and their catalogs, without deleting anything"
  task load: :environment do
    templates = SheetTemplates::PredefinedLoader.new.call
    templates.each do |sheet_template|
      puts "#{sheet_template.name} (#{sheet_template.locale}): #{sheet_template.catalog_entries.count} catalog entries"
    end
  end

  # After a label of a field changed in a template (sheet_templates:load first): the tables made before keep their
  # copy of the template; this copies the new label of that one field into them.
  # bin/rails "sheet_templates:refresh_field_label[inspiration]", or on Heroku:
  # heroku run bin/rails "sheet_templates:refresh_field_label[inspiration]" -a fumble-quest
  desc "Copy the label of one field of the sheet from its template into the tables made before"
  task :refresh_field_label, [:field_key] => :environment do |_task, arguments|
    changed = SheetTemplates::FieldLabelRefresher.new(arguments.fetch(:field_key)).call
    puts "#{changed} table(s) changed"
  end

  # After the actions of a turn changed in a template (sheet_templates:load first), for the tables made before.
  # bin/rails sheet_templates:refresh_turn_actions, or on Heroku:
  # heroku run bin/rails sheet_templates:refresh_turn_actions -a fumble-quest
  desc "Copy the actions of a turn from their template into the tables made before"
  task refresh_turn_actions: :environment do
    changed = SheetTemplates::TurnActionsRefresher.new.call
    puts "#{changed} table(s) changed"
  end
end
