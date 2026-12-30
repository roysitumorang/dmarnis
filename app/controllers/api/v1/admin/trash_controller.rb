# The trash holds one type at a time: ?type=articles (the default), comments, ...
class Api::V1::Admin::TrashController < Api::V1::Admin::BaseController
  before_action :find_type
  before_action :find_item, only: %i[update destroy]

  def index
    page = present.page(paginate(@trash.items.order(deleted_at: :desc, id: :desc))) { |item| present.trashed(item) }
    logins = User.where(id: page[:items].pluck(:deleted_by)).pluck(:id, :login).to_h
    page[:items].each { |item| item[:deleted_by] = logins[item[:deleted_by]] }
    render json: page.merge(type: @type, types: @types, days: Trashable::TRASH_DAYS)
  end

  def update
    @item.restore!
    render json: { id: @item.id }
  end

  # A whole site is too much to lose to one click, so it always waits.
  def destroy
    return render_error("A site is removed when its #{Trashable::TRASH_DAYS} days are over.", :forbidden) if @type == "sites"

    @item.destroy!
    head :no_content
  end

  private

  def find_type
    @types = Trash.types_for(current_user, site)
    @type = params[:type].presence || "articles"
    return render_error("Not found", :not_found) unless Trash::TYPES.key?(@type)
    return render_error("You can't open this part of the trash.", :forbidden) unless @types.include?(@type)

    @trash = Trash.new(site, @type)
  end

  def find_item
    @item = @trash.items.find(params[:id])
    require_ownership_of(@item) if %w[articles assets].include?(@type)
  end
end
