require "test_helper"

class ThemeTest < ActiveSupport::TestCase
  setup do
    @site = create_site
    @theme = @site.theme
  end

  test "a new site gets its own copy of the default theme" do
    assert_equal "Tidewater", @theme.title
    assert_empty Theme::REQUIRED - (@theme.layouts + @theme.templates).map { |file| file.basename.to_s }
  end

  test "file names can't leave the theme" do
    [ "../x.css", "a/b.css", "/etc/passwd", "x.rb", "..", ".css", "a.css\n" ].each { |name| assert_nil @theme.locate(name), name }
    assert_raises(Theme::Error) { @theme.write("../../x.liquid", "x") }
    assert_nil @site.find_theme("../site-1")
  end

  test "required templates can't be deleted" do
    assert_raises(Theme::Error) { @theme.delete("single.liquid") }
    @theme.write("extra.liquid", "x")
    @theme.delete("extra.liquid")
    assert_nil @theme.find("extra.liquid")
  end

  test "export and import round trip" do
    copy = Theme.import(StringIO.new(@theme.to_zip), root: @site.themes_path, name: "Default.zip")
    assert_equal "default_2", copy.name
    assert_equal @theme.find("main.css").read, copy.find("main.css").read
  end

  test "import keeps only theme files and refuses anything that isn't a theme" do
    zip = build_zip("layouts/layout.liquid" => "ok", "../../evil.liquid" => "x", "templates/x.rb" => "x", "images/a/b.png" => "x", "config.ru" => "x")
    theme = Theme.import(StringIO.new(zip), root: @site.themes_path, name: "odd")
    assert_equal %w[layouts/layout.liquid], theme.path.glob("**/*").select(&:file?).map { |f| f.relative_path_from(theme.path).to_s }
    assert_raises(Theme::Error) { Theme.import(StringIO.new(build_zip("a.txt" => "x")), root: @site.themes_path, name: "bad") }
    assert_raises(Theme::Error) { Theme.import(StringIO.new("not a zip"), root: @site.themes_path, name: "bad") }
    assert_nil @site.find_theme("bad")
  end

  private

  def build_zip(files)
    Zip::OutputStream.write_buffer { |zip| files.each { |name, data| zip.put_next_entry(name); zip.write(data) } }.string
  end
end
