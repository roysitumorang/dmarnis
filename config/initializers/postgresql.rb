# Every "datetime" column in a migration is a timestamptz.
ActiveSupport.on_load(:active_record_postgresqladapter) { self.datetime_type = :timestamptz }
