class Paginator
  include Enumerable

  attr_reader :page, :per_page, :total

  def initialize(scope, page:, per_page:)
    @per_page = per_page
    @total = scope.count
    @page = page.to_i.clamp(1, pages)
    @records = scope.limit(per_page).offset((@page - 1) * per_page).to_a
  end

  def each(&) = @records.each(&)
  def pages = [ (total / per_page.to_f).ceil, 1 ].max
  def previous_page = (page - 1 if page > 1)
  def next_page = (page + 1 if page < pages)
end
