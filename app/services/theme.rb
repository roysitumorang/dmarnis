require "zip"

# A theme is a directory of Liquid templates and static files:
#
#   about.yml  preview.png  layouts/  templates/  stylesheets/  javascripts/  images/
class Theme
  class Error < StandardError; end

  NAME = /\A[a-z0-9][a-z0-9_\-]*\z/i
  FILENAME = /\A[a-z0-9_][\w\-]*(\.[\w\-]+)*\z/i
  DIRECTORIES = %w[layouts templates stylesheets javascripts images].freeze
  ROOT_FILES = %w[about.yml preview.png].freeze
  CONTENT_TYPES = {
    ".css" => "text/css", ".js" => "text/javascript", ".png" => "image/png", ".gif" => "image/gif",
    ".jpg" => "image/jpeg", ".jpeg" => "image/jpeg", ".webp" => "image/webp", ".avif" => "image/avif",
    ".svg" => "image/svg+xml", ".ico" => "image/x-icon", ".woff2" => "font/woff2"
  }.freeze
  TEXT = %w[.liquid .css .js].freeze
  TEMPLATE_TYPES = %w[section single archive search tag error].freeze
  REQUIRED = (TEMPLATE_TYPES.map { |type| "#{type}.liquid" } + %w[layout.liquid]).freeze
  MAX_FILES = 500
  MAX_BYTES = 30.megabytes

  attr_reader :path

  def initialize(path)
    @path = Pathname(path)
  end

  def name = path.basename.to_s
  def to_param = name
  def ==(other) = other.is_a?(Theme) && other.path == path

  def about
    @about ||= begin
      file = path.join("about.yml")
      data = file.file? ? YAML.safe_load(file.read) : nil
      data.is_a?(Hash) ? data : {}
    rescue Psych::Exception
      {}
    end
  end

  def title = about["title"].presence || name
  def author = about["author"]
  def summary = about["summary"]
  def version = about["version"]
  def homepage = about["homepage"].to_s[%r{\Ahttps?://.*}]
  def preview = path.join("preview.png").then { |file| file if file.file? }

  def layouts = files("layouts")
  def templates = files("templates")
  def resources = files("stylesheets") + files("javascripts") + files("images")

  # Resolves a bare file name to its place in the theme, or nil if the name isn't allowed.
  def locate(filename)
    filename = filename.to_s
    return unless filename.match?(FILENAME)

    directory =
      case File.extname(filename).downcase
      when ".liquid" then filename.match?(/layout\.liquid\z/) || filename.start_with?("layout") ? "layouts" : "templates"
      when ".css" then "stylesheets"
      when ".js" then "javascripts"
      when *CONTENT_TYPES.keys then "images"
      end
    path.join(directory, filename) if directory
  end

  def find(filename) = locate(filename).then { |file| file if file&.file? }

  def write(filename, data)
    file = locate(filename) or raise Error, "#{filename} isn't a valid theme file name"
    self.class.check_syntax!(filename, data)
    file.dirname.mkpath
    file.binwrite(data)
    file
  end

  def delete(filename)
    raise Error, "#{filename} is required and can't be deleted" if REQUIRED.include?(filename)

    find(filename)&.delete or raise Error, "#{filename} doesn't exist"
  end

  # The section's or site's own choice first, then the default for that page type.
  def template_for(type, *preferred)
    [ *preferred, type.to_s, *("section" if type == :page_list) ].compact_blank.each do |candidate|
      file = find("#{candidate.to_s.delete_suffix('.liquid')}.liquid")
      return file if file
    end
    raise Error, "The theme \"#{name}\" has no #{type}.liquid"
  end

  def render(template, layout, assigns, registers)
    environment = LiquidSupport.environment
    registers = registers.merge(file_system: Liquid::LocalFileSystem.new(path.join("templates").to_s))
    inner = Liquid::Template.parse(template.read, environment:)
    content = inner.render(assigns, registers: registers.dup)
    return content unless layout

    # Variables assigned in the page are visible in the layout too.
    Liquid::Template.parse(layout.read, environment:)
                    .render(assigns.merge(inner.instance_assigns, "content_for_layout" => content), registers: registers.dup)
  end

  def to_zip
    Zip::OutputStream.write_buffer { |zip|
      entries = ROOT_FILES.map { |file| path.join(file) } + DIRECTORIES.flat_map { |directory| files(directory) }
      entries.select(&:file?).each do |file|
        zip.put_next_entry(file.relative_path_from(path).to_s)
        zip.write(file.binread)
      end
    }.string
  end

  # Unpacks an uploaded zip. Only known directories and extensions are kept, and
  # sizes are counted while reading because a zip header can lie about them.
  def self.import(io, root:, name:)
    base = name.to_s.sub(/\.zip\z/i, "").parameterize(separator: "_").presence || "theme"
    number = 1
    name = base
    name = "#{base}_#{number += 1}" while root.join(name).exist?
    destination = root.join(name)
    contents = read_zip(io)
    raise Error, "The zip has no layouts/layout.liquid" unless contents.key?("layouts/layout.liquid")

    contents.each { |relative, data| check_syntax!(relative, data) }
    contents.each do |relative, data|
      file = destination.join(relative)
      file.dirname.mkpath
      file.binwrite(data)
    end
    new(destination)
  rescue Zip::Error, Zlib::Error => e
    raise Error, "The zip couldn't be read (#{e.message})"
  end

  def self.check_syntax!(filename, data)
    return unless filename.end_with?(".liquid")

    Liquid::Template.parse(data.dup.force_encoding(Encoding::UTF_8), environment: LiquidSupport.environment)
  rescue Liquid::Error, ArgumentError => e
    raise Error, "#{File.basename(filename)} has a mistake: #{e.message}"
  end

  def self.read_zip(io)
    contents = {}
    total = 0
    Zip::File.open_buffer(io) do |zip|
      zip.each do |entry|
        next unless entry.file? && importable?(entry.name)
        raise Error, "The zip has too many files" if contents.size >= MAX_FILES

        data = entry.get_input_stream.read(MAX_BYTES - total + 1).to_s
        total += data.bytesize
        raise Error, "The theme is too large" if total > MAX_BYTES

        contents[entry.name] = data
      end
    end
    contents
  end
  private_class_method :read_zip

  def self.importable?(entry_name)
    return true if ROOT_FILES.include?(entry_name)

    directory, filename, extra = entry_name.split("/")
    extra.nil? && filename.to_s.match?(FILENAME) && DIRECTORIES.include?(directory) &&
      (File.extname(filename) == ".liquid" || CONTENT_TYPES.key?(File.extname(filename).downcase))
  end
  private_class_method :importable?

  private

  def files(directory)
    folder = path.join(directory)
    folder.directory? ? folder.children.select { |file| file.file? && file.basename.to_s.match?(FILENAME) }.sort : []
  end
end
