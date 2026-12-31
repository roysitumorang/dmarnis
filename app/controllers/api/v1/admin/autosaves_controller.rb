class Api::V1::Admin::AutosavesController < Api::V1::Admin::BaseController
  # Copies left by closed tabs: for one article, or for articles never saved.
  def index
    autosaves = site.autosaves.where(user: current_user, article_id: params[:article_id].presence)
    render json: autosaves.newest_first.limit(5).map { |autosave| present.autosave(autosave) }
  end

  def update
    return render_error("Not found", :not_found) unless params[:id].match?(/\A#{Permalink::UUID}\z/)

    article = site.articles.find(params[:article_id]) if params[:article_id].present?
    fields = params.expect(article: [ *Autosave::FIELDS, section_ids: [] ])
    autosave = site.autosaves.find_or_initialize_by(id: params[:id], user: current_user)
    autosave.assign_attributes(article:, fields: fields.to_h, updated_at: Time.current)
    # The savepoint keeps the request's transaction usable after a conflict.
    saved = Autosave.transaction(requires_new: true) { autosave.save }
    saved ? head(:no_content) : render_error("This is too long to keep a copy of.", :content_too_large)
  rescue ActiveRecord::RecordNotUnique # the id belongs to someone else
    render_error "Not found", :not_found
  end

  def destroy
    site.autosaves.find_by!(id: params[:id], user: current_user).destroy!
    head :no_content
  end
end
