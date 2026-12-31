# Names the person behind the changes in a block. The triggers read the setting
# and fill in created_by, updated_by, deleted_by and the log. It only lasts for
# the transaction, so it can never stick to a connection and credit someone else.
module Audit
  SETTING = "dmarnis.user_id"

  def self.as(user)
    ApplicationRecord.transaction do
      previous = current
      set(user&.id)
      yield.tap { set(previous) }
    end
  end

  def self.current = ApplicationRecord.connection.select_value("SELECT current_setting('#{SETTING}', true)").presence

  def self.set(id)
    connection = ApplicationRecord.connection
    connection.execute("SELECT set_config('#{SETTING}', #{connection.quote(id.to_s)}, true)")
  end
  private_class_method :set
end
