# The choices forms offer.
class Api::V1::Admin::OptionsController < Api::V1::Admin::BaseController
  def show
    render json: { filters: TextFilter.options.map { |label, value| { label:, value: } }, timezones: TZInfo::Timezone.all_identifiers,
                   asset_kinds: Asset::KINDS.keys + %w[other], sections: site.sections.map { |section| present.section(section) },
                   comment_age: site.comment_age }
  end
end
