class Admin::AutosavesController < Admin::BaseController
  def update
    return head(:not_found) unless params[:id].match?(/\A#{Permalink::UUID}\z/)

    article = site.articles.find(params[:article_id]) if params[:article_id].present?
    fields = params.expect(article: [ *Autosave::FIELDS, section_ids: [] ])
    autosave = site.autosaves.find_or_initialize_by(id: params[:id], user: current_user)
    autosave.assign_attributes(article:, fields: fields.to_h)
    autosave.updated_at = Time.current
    head(autosave.save ? :no_content : :content_too_large)
  rescue ActiveRecord::RecordNotUnique # the id belongs to someone else
    head :not_found
  end

  def destroy
    site.autosaves.find_by!(id: params[:id], user: current_user).destroy!
    redirect_back_or_to admin_articles_path, notice: "The unsaved copy was discarded.", status: :see_other
  end
end
