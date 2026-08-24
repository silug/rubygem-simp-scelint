# frozen_string_literal: true

require 'scelint'
require 'thor'
require 'logger'
require 'shellwords'

# SCELint CLI
class Scelint::CLI < Thor
  def self.exit_on_failure?
    true
  end

  DEFAULTS_FILE = '.scelint'

  # Load default arguments from .scelint in the current directory.
  # Each non-blank, non-comment line may contain one or more arguments,
  # split as a shell would, so quoted arguments work as on the command line.
  def self.load_defaults
    return [] unless File.exist?(DEFAULTS_FILE)
    File.readlines(DEFAULTS_FILE, chomp: true)
        .reject { |line| line.strip.empty? || line.strip.start_with?('#') }
        .flat_map { |line| Shellwords.split(line) }
  end

  # When the first argument is not a known subcommand or an option flag,
  # treat all arguments as paths for the default `lint` command.
  def self.start(given_args = ARGV, config = {})
    args = load_defaults + given_args
    if args.first && !args.first.start_with?('-') && !all_commands.key?(args.first)
      args = ['lint'] + args
    end
    super(args, config)
  end

  class_option :quiet, type: :boolean, aliases: '-q', default: false
  class_option :verbose, type: :boolean, aliases: '-v', default: false
  class_option :debug, type: :boolean, aliases: '-d', default: false

  desc 'lint PATH', 'Lint all files in PATH'
  option :strict, type: :boolean, aliases: '-s', default: false
  option :allow_reserved_words, type: :boolean, default: false
  option :allow_revision_drift, type: :string, repeatable: true, banner: 'PATTERN',
                                desc: 'Let two files whose names both match PATTERN name different revisions of the same DISA rule (repeatable)'
  # A String rather than an Array: Thor's array options consume every following
  # argument, which would swallow the paths.
  option :resource_identity,
         type: :string,
         banner: 'PARAMETER=FIELD[,FIELD][;...]',
         desc: 'Sub-keys that identify a resource within a hash parameter, e.g. simp_windows::registry_values=key,value'
  def lint(*paths)
    paths = ['.'] if paths.nil? || paths.empty?
    lint = Scelint::Lint.new(
      paths,
      logger: logger,
      allow_reserved_words: options[:allow_reserved_words],
      allow_revision_drift: options[:allow_revision_drift] || [],
      resource_identity: resource_identity,
    )

    count = lint.files.count

    if count.zero?
      logger.error 'No SCE data found.'
      exit 0
    end

    lint.errors.each do |error|
      logger.error error
    end

    lint.warnings.each do |warning|
      logger.warn warning
    end

    lint.notes.each do |note|
      logger.info note
    end

    message = "Checked #{count} files."
    if lint.errors.empty?
      message += '  No errors.'
      exit_code = 0
    else
      message += "  #{lint.errors.count} errors."
      exit_code = 1
    end

    unless lint.warnings.empty?
      message += "  #{lint.warnings.count} warnings."
      exit_code = 1 if options[:strict]
    end

    message += " #{lint.notes.count} notes." unless lint.notes.empty?

    logger.info message
    exit exit_code
  rescue => e
    logger.fatal e.message
    logger.debug e.backtrace.join("\n")
    exit 1
  end
  default_task :lint

  private

  # Parse --resource-identity arguments into a parameter to fields mapping
  #
  # @return [Hash{String => Array<String>}]
  def resource_identity
    options[:resource_identity].to_s.split(';').each_with_object({}) do |argument, result|
      parameter, fields = argument.split('=', 2)

      if fields.nil? || fields.empty?
        logger.warn "Ignoring malformed --resource-identity '#{argument}', expected PARAMETER=FIELD[,FIELD]"
        next
      end

      result[parameter] = fields.split(',')
    end
  end

  def logger
    return @logger if @logger
    @logger = Logger.new(STDOUT)
    if options[:quiet]
      @logger.level = Logger::FATAL
    elsif options[:debug]
      @logger.level = Logger::DEBUG
    elsif options[:verbose]
      @logger.level = Logger::INFO
    else
      @logger.level = Logger::INFO
      @logger.formatter = proc do |_severity, _datetime, _progname, msg|
        "#{msg}\n"
      end
    end
    @logger
  end
end
