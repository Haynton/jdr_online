# The one address of the site (config.x.site_host, APP_HOST in production): config/routes.rb sends any other there.
# A bare host name only: a mistyped one (https://, a port, a slash) would match no request and send every page away
class SiteHost
  BARE_HOST_NAME = /\A[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)+\z/
  # Asked by a certificate authority on the address itself (Heroku ACM): never sent away
  CERTIFICATE_CHALLENGE_PATH = "/.well-known/acme-challenge/".freeze

  def self.current
    new(Rails.configuration.x.site_host)
  end

  def initialize(configured)
    @configured = configured.to_s.strip.downcase
  end

  def name
    @configured if @configured.match?(BARE_HOST_NAME)
  end

  def mistyped?
    @configured.present? && name.nil?
  end

  def sends_away?(request)
    return false if name.nil?
    return false if request.path.start_with?(CERTIFICATE_CHALLENGE_PATH)

    request.host.to_s.downcase != name
  end

  def url_for(request)
    "https://#{name}#{request.fullpath}"
  end
end
