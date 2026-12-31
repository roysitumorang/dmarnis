require "test_helper"

class SchemaTest < ActiveSupport::TestCase
  test "every table has a UUID v7 key and every reference matches it" do
    connection = ActiveRecord::Base.connection
    (connection.tables - %w[schema_migrations ar_internal_metadata]).each do |table|
      id = connection.columns(table).find { |column| column.name == "id" }
      assert_equal [ :uuid, "uuidv7()" ], [ id.type, id.default_function ], table
      connection.columns(table).select { |column| column.name.end_with?("_id") && !column.name.start_with?("active_job_") }.each do |column|
        assert_equal :uuid, column.type, "#{table}.#{column.name}"
      end
    end
  end

  test "ids sort by creation" do
    sites = 5.times.map { |n| create_site(host: "s#{n}.example") }
    assert_equal sites.map(&:id), sites.map(&:id).sort
    assert_equal "7", sites.first.id[14]
  end

  test "search can use both of its indexes" do
    Article.transaction do
      Article.connection.execute("SET LOCAL enable_seqscan = off")
      plan = Article.search("buffers").explain.inspect
      assert_match "index_articles_on_title_trigrams", plan
      assert_match "index_articles_on_search_vector", plan
    end
  end
end
