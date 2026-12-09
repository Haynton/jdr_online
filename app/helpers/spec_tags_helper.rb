# The shared names that tie a piece of the application to the same piece of its mockup, so both can be measured and
# compared (docs/prototypes/turn-card-handoff.md). Written in development and test only: production pages stay clean
module SpecTagsHelper
  # data: spec_tag("turn-card.name"), or merged: data: { controller: "…", **spec_tag("turn-card") }
  def spec_tag(name)
    return {} if name.blank? || !Rails.env.local?

    { spec: name }
  end
end
