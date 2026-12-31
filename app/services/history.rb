# Reads the change log for the admin. A site's administrators see what happened in
# their site; rows that belong to no single site, such as users, tags and links,
# are for global administrators.
class History
  PER_PAGE = 30
  VALUE_LIMIT = 500
  NAMES = { "articles" => :title, "assets" => :title, "sites" => :title, "sections" => :name, "tags" => :name,
            "users" => :login, "redirects" => :source, "comments" => :author }.freeze

  def initialize(site, everything: false)
    @scope = everything ? AuditLog.where(site_id: [ site.id, nil ]) : AuditLog.where(site_id: site.id)
  end

  # Newest first. Pages follow on from the last entry seen, so new changes don't
  # shift them and nothing has to be counted.
  def page(table: nil, row_id: nil, user_id: nil, action: nil, before: nil)
    filters = { table_name: table, row_id:, user_id:, action: }.compact_blank
    logs = @scope.where(filters).order(created_at: :desc, id: :desc)
    if before.present? && (last = @scope.find_by(id: before))
      logs = logs.where("(created_at, id) < (?, ?)", last.created_at, last.id)
    end
    logs = logs.limit(PER_PAGE + 1).to_a
    { items: describe(logs.first(PER_PAGE)), next: (logs[PER_PAGE - 1].id if logs.size > PER_PAGE) }
  end

  private

  def describe(logs)
    logins = User.where(id: logs.map(&:user_id)).pluck(:id, :login).to_h
    names = last_names(logs).merge(current_names(logs))
    logs.map do |log|
      { id: log.id, table: log.table_name, row_id: log.row_id, action: log.action, created_at: log.created_at, user: logins[log.user_id],
        name: names[log.row_id] || logged_name(log), changes: changes(log) }
    end
  end

  def current_names(logs)
    logs.group_by(&:table_name).slice(*NAMES.keys).reduce({}) do |names, (table, entries)|
      names.merge(table.classify.constantize.where(id: entries.map(&:row_id)).pluck(:id, NAMES[table]).to_h)
    end
  end

  # What rows that are gone were called when they were removed.
  def last_names(logs)
    AuditLog.where(action: "delete", row_id: logs.map(&:row_id)).to_h { |log| [ log.row_id, logged_name(log) ] }
  end

  def logged_name(log) = (log.new_values || log.old_values)&.[](NAMES[log.table_name].to_s)

  # Creating and deleting list what the row held; there is nothing to compare.
  def changes(log)
    old, new = log.old_values || {}, log.new_values || {}
    (old.keys | new.keys).without("id", "site_id", "deleted_at").filter_map do |field|
      { field:, old: shorten(old[field]), new: shorten(new[field]) } if old[field].present? || new[field].present? || old[field] != new[field]
    end
  end

  def shorten(value) = value.is_a?(String) ? value.truncate(VALUE_LIMIT) : value
end
