# What someone may see and bring back from the trash. Everyone can handle articles,
# comments and files; the rest needs the rights that managing it needs.
class Trash
  TYPES = {
    "articles" => :member, "comments" => :member, "assets" => :member,
    "sections" => :site_admin, "redirects" => :site_admin, "sites" => :global_admin
  }.freeze

  def self.types_for(user, site)
    allowed = [ :member, (:site_admin if user.admin_of?(site)), (:global_admin if user.admin?) ]
    TYPES.select { |_, right| allowed.include?(right) }.keys
  end

  def initialize(site, type)
    @site = site
    @type = type
  end

  def items
    case @type
    when "articles" then @site.all_articles.trashed.includes(:user)
    # A comment on a deleted article comes back with the article.
    when "comments" then Comment.trashed.on_kept_articles.where(site: @site).includes(:article)
    when "assets" then @site.all_assets.trashed.with_attached_file
    when "sections" then @site.all_sections.trashed
    when "redirects" then Redirect.trashed.where(site: @site)
    when "sites" then Site.trashed
    end
  end
end
