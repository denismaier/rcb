# frozen_string_literal: true

# Corpus sweep driver — outer driver over the article trees for the
# ConTeXt-Update-Ritual (docs/setup.md §7). Runs one engine subprocess per
# article (clean_build + build_all); the engine stays article-scoped by
# design. Publication state is never touched: outputs are redirected to
# <article>/.sweep/<run-name>/ via the RCB_OUTPUT_DIR config hook
# (pub/rcb.config.rb). Spec: pub/docs/dev/sweep-driver.md.

require 'pathname'
require 'optparse'

# SweepDriver collects article leaves under a root, sweeps them one by one
# and renders a summary with fail classification. The per-task runner is
# injectable, so the pure logic is testable without an engine.
class SweepDriver
  EXCLUDE_PATTERN   = / - Kopie\z/          # Windows copy trap (endelman 2026-12-17)
  SOURCE_EXTENSIONS = %w[md docx odt tex]  # SOURCE_FORMATS entry types (Phase 17)
  BUILD_TASKS       = %w[clean_build build_all]

  attr_reader :root, :results, :run_name, :rcb_cmd

  def initialize(root: Pathname.new('pub'), rcb_cmd: 'rcb', run_name: nil, runner: nil)
    @root     = Pathname.new(root).expand_path
    @rcb_cmd  = rcb_cmd
    @run_name = run_name || Time.now.strftime('%Y%m%d-%H%M')
    @runner   = runner || method(:spawn_task)
    @results  = []
  end

  # --- enumeration -----------------------------------------------------------

  # Article leaf: directory with rcb.rake whose descendants contain no
  # further rcb.rake. Cascade levels (journal/volume) carry their own
  # rakefiles, so the rakefile count is larger than the article count.
  def articles
    return @articles if @articles

    rakefile_dirs = collect_rakefile_dirs(@root).to_a
    @articles = rakefile_dirs.reject { |dir| rakefile_below?(dir) }.sort
  end

  private def rakefile_below?(dir)
    # collect_rakefile_dirs starts at +dir+ and only ever yields dirs below
    # it, so the start level is excluded by construction.
    collect_rakefile_dirs(dir).any?
  end

  # Yields rakefile-bearing directories below +start+ (never +start+ itself).
  # Skips dot directories and copy-trap subtrees — a " - Kopie" dir neither
  # counts as an article nor makes a level above it non-leaf.
  private def collect_rakefile_dirs(start)
    Enumerator.new do |yielder|
      visit = lambda do |dir|
        Dir.each_child(dir) do |child|
          next if child.start_with?('.') || child.match?(EXCLUDE_PATTERN)
          path = dir + child
          next unless path.directory?
          yielder << path if (path + 'rcb.rake').exist?
          visit.call(path)
        end
      end
      visit.call(start)
    end
  end

  # --- classification ---------------------------------------------------------

  # A failed article counts as article-related when source/ holds no
  # entry-format file (WIP case: images only, no md/docx/odt/tex).
  def self.source_missing?(article_dir)
    exts = SOURCE_EXTENSIONS.join(',')
    Dir.glob((article_dir + 'source' + '**' + "*.{#{exts}}").to_s).empty?
  end

  # --- sweep ------------------------------------------------------------------

  def run
    articles.each do |article|
      seconds = 0.0
      ok      = true
      BUILD_TASKS.each do |task|
        t0 = Process.clock_gettime(Process::CLOCK_MONOTONIC)
        code = @runner.call(task_env: env_for(article), cwd: article, task: task)
        seconds += Process.clock_gettime(Process::CLOCK_MONOTONIC) - t0
        ok = false unless code.zero?
      end
      @results << {
        article:        relative(article).to_s,
        status:         ok ? :ok : :fail,
        seconds:        seconds.round(1),
        classification: ok ? nil : classify(article)
      }
    end
    self
  end

  private def env_for(_article)
    { 'RCB_OUTPUT_DIR' => ".sweep/#{@run_name}" }
  end

  private def classify(article)
    SweepDriver.source_missing?(article) ? 'article (missing source)' : 'unclassified'
  end

  private def relative(article)
    article.relative_path_from(@root)
  end

  # Default runner: streams the engine's live output and returns its exit status
  # (0 success, other failure, 127 on spawn error; continue-on-error keeps the
  # sweep going either way). The rcb command must be PATH-resolvable.
  private def spawn_task(task_env:, cwd:, task:)
    cmd = "#{@rcb_cmd} #{task}"
    full = Gem.win_platform? ? "cmd /c #{cmd}" : cmd
    system(task_env, full, chdir: cwd.to_s)
    return $?.exitstatus if $?

    127
  end

  # --- reporting --------------------------------------------------------------

  def summary
    lines = []
    lines << "corpus sweep run #{@run_name} — rcb: #{@rcb_cmd} — " \
             "context tree: #{ENV['RCB_CONTEXT_TREE'] || '-'}"
    lines << "outputs: <article>/.sweep/#{@run_name}/ (publication output/ untouched)"
    lines << ''

    width = @results.map { |r| r[:article].length }.max.to_i + 2
    header = format("%-#{width}s  %-6s  %-8s  %s", 'Article', 'Status', 'Secs', 'Classification')
    lines << header
    lines << '-' * header.length
    @results.each do |r|
      lines << format("%-#{width}s  %-6s  %-8s  %s",
                      r[:article], r[:status].to_s.upcase, r[:seconds], r[:classification] || '-')
    end

    ok_count  = @results.count { |r| r[:status] == :ok }
    failed    = @results.reject { |r| r[:status] == :ok }
    lines << ''
    lines << "#{@results.size} articles: #{ok_count} OK, #{failed.size} fail " \
             "(#{failed.count { |r| r[:classification] == 'article (missing source)' }} article-related, " \
             "#{failed.count { |r| r[:classification] == 'unclassified' }} unclassified)"
    lines << verdict
    lines.join("\n")
  end

  def exit_code
    @results.any? { |r| r[:classification] == 'unclassified' } ? 1 : 0
  end

  private def verdict
    red = @results.any? { |r| r[:classification] == 'unclassified' }
    red ? 'RED — unclassified failure(s), likely engine finding' \
        : 'GREEN — engine finding clean (article-related fails, if any)'
  end
end

# --- CLI ----------------------------------------------------------------------

if __FILE__ == $PROGRAM_NAME
  options = { root: 'pub', rcb: 'rcb' }
  OptionParser.new do |o|
    o.banner = "Usage: ruby sweep.rb [options]\n\n" \
               'Corpus sweep driver — one engine subprocess per article; ' \
               "outputs go to <article>/.sweep/<run-name>/.\n"
    o.on('--root DIR',  'Tree to sweep (default: pub)')            { |v| options[:root] = v }
    o.on('--name NAME', 'Run name (default: timestamp)')           { |v| options[:name] = v }
    o.on('--rcb CMD',   'rcb invocation (default: rcb; rcb-dev for the working tree)') { |v| options[:rcb] = v }
    o.on('--report FILE', 'Also write the summary to a file')      { |v| options[:report] = v }
    o.on('--list',      'Enumerate articles and exit')             { |v| options[:list] = v }
    o.on('-h', '--help', 'Show this help') { puts o; exit }
  end.parse!

  driver = SweepDriver.new(root: options[:root], rcb_cmd: options[:rcb], run_name: options[:name])

  if options[:list]
    driver.articles.each { |a| puts a }
    puts "#{driver.articles.size} articles under #{driver.root}"
    exit
  end

  puts "Sweeping #{driver.articles.size} articles (run: #{driver.run_name}) — " \
       "live engine output follows.\n\n"
  t0 = Time.now
  driver.run
  summary = driver.summary
  puts summary
  puts "sweep duration: #{(Time.now - t0).round(1)}s\n\n"
  File.write(options[:report], summary + "\n") if options[:report]
  exit driver.exit_code
end
