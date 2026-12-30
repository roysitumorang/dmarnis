class Api::V1::Admin::VersionsController < Api::V1::Admin::BaseController
  def show
    version = site.articles.find(params[:article_id]).versions.find_by!(version: params[:version])
    render json: version.slice(:version, :title, :excerpt, :body, :filter, :created_at)
  end
end
