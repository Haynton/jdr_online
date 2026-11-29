# The password managers (Safari and its passwords, 1Password, LastPass...) offer the logins saved on the device in
# the fields they take for a login. Wanted on the pages of sign in and sign up only (decision of 29 November): every
# other field that looks like one (a username to invite, an address or a password changed in the settings) carries
# these marks, autocomplete off, and a name without « username » or « email » where Safari read one
module PasswordManagersHelper
  IGNORED_BY_PASSWORD_MANAGERS = { '1p_ignore': "", lpignore: "true", form_type: "other" }.freeze

  def ignored_by_password_managers
    IGNORED_BY_PASSWORD_MANAGERS
  end
end
