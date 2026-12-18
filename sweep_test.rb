# frozen_string_literal: true
# Tests for the corpus sweep driver (sweep.rb). Pure logic only — the
# subprocess loop is injected as a runner, so no engine/build is touched.

require 'tmpdir'
require 'fileutils'
require 'minitest/autorun'

require_relative 'sweep'

class SweepTest < Minitest::Test
  def setup
    @root = Pathname.new(Dir.mktmpdir('sweep-test')).realpath
  end

  def teardown
    FileUtils.remove_entry(@root)
  end

  # rcb.rake present, no descendant has one => article.
  # volume/journal levels have rcb.rake too => NOT articles (leaf rule).
  def test_enumerates_only_leaf_articles
    mk_article('pub/journal/volume_2026/article-a')
    mk_rakefile('pub/journal/volume_2026')           # volume level (non-leaf)
    mk_article('pub/journal/volume_2026/article-b')
    mk_article('pub/other/article-c/nested-deeper')  # depth does not matter

    driver = SweepDriver.new(root: @root + 'pub', runner: null_runner)
    assert_equal(
      [path('/pub/journal/volume_2026/article-b'),
       path('/pub/journal/volume_2026/article-a'),
       path('/pub/other/article-c/nested-deeper')].sort,
      driver.articles.map(&:to_s)
    )
  end

  def test_excludes_kopie_subtrees
    mk_article('pub/journal/volume_2026/article-a')
    mk_article('pub/journal/volume_2026/article-c - Kopie')

    driver = SweepDriver.new(root: @root + 'pub', runner: null_runner)
    assert_equal([path('/pub/journal/volume_2026/article-a')], driver.articles.map(&:to_s))
  end

  # The WIP case (reich 2026-12-17): source/ holds only images.
  def test_source_without_entry_file_is_article_related
    dir = mk_dir('pub/article-wip')
    mk_file('pub/article-wip/source/images/foto.png')
    assert(SweepDriver.source_missing?(dir))
  end

  def test_source_with_entry_file_is_not_flagged
    dir = mk_dir('pub/article-ok')
    mk_file('pub/article-ok/source/images/foto.png')
    mk_file('pub/article-ok/source/jndf-2026-18-x.docx')
    refute(SweepDriver.source_missing?(dir))
    mk_file('pub/article-ok/source/notes.md')
    refute(SweepDriver.source_missing?(dir))
  end

  def test_continues_on_error_and_collects_all_results
    mk_article('pub/journal/volume_2026/article-a')
    mk_article('pub/journal/volume_2026/article-b')

    exits = Hash.new { 0 }           # default: success
    exits['article-a'] = 1           # article-a fails, article-b must still run
    stub = StubRunner.new(exits)
    driver, = run_sweep_with_stub(stub)

    assert_equal(2, driver.results.size)
    statuses = driver.results.to_h { |r| [File.basename(r[:article]), r[:status]] }
    assert_equal(:fail, statuses['article-a'])
    assert_equal(:ok, statuses['article-b'])
    assert_equal(4, stub.invocations.size) # 2 tasks x 2 articles
  end

  def test_sweep_output_dir_points_to_sweep_scratch
    mk_article('pub/journal/volume_2026/article-a')
    stub = StubRunner.new
    driver, = run_sweep_with_stub(stub, name: 'run1')

    tasks = stub.invocations.map { |i| i[:task] }.uniq
    assert_equal(%w[clean_build build_all].sort, tasks.sort)
    assert_includes stub.invocations[0][:env], 'RCB_OUTPUT_DIR'
    assert_equal '.sweep/run1', stub.invocations[0][:env]['RCB_OUTPUT_DIR']
  end

  def test_summary_reports_fail_classification_and_verdict
    # article-a = WIP fixture: rakefile + source images only, no entry file.
    mk_rakefile('pub/journal/volume_2026/article-a')
    mk_file('pub/journal/volume_2026/article-a/source/images/foto.png')
    mk_article('pub/journal/volume_2026/article-b')

    exits = Hash.new { 0 }
    exits['article-a'] = 1                       # WIP case: no entry file
    stub = StubRunner.new(exits)
    driver, = run_sweep_with_stub(stub)

    summary = driver.summary
    assert_includes summary, 'article-a'
    assert_includes summary, 'FAIL'
    assert_includes summary, 'article (missing source)'
    assert_includes summary, 'GREEN'
    assert_equal 0, driver.exit_code

    # same failure with an entry file present => unclassified => RED, exit 1
    mk_file('pub/journal/volume_2026/article-a/source/a.md')
    driver2, = run_sweep_with_stub(stub)
    summary = driver2.summary
    assert_includes summary, 'unclassified'
    assert_includes summary, 'RED'
    assert_equal 1, driver2.exit_code
  end

  # --- helpers -----------------------------------------------------------

  def path(rel)
    (@root.to_s + rel).tr('\\', '/')
  end

  def mk_dir(rel)
    mk_file("#{rel}/source/images/foto.png") # images only => not an input
    @root + rel
  end

  def mk_rakefile(rel)
    dir = @root + rel
    FileUtils.mkdir_p(dir)
    FileUtils.touch(dir + 'rcb.rake')
    dir
  end

  def mk_article(rel)
    mk_rakefile(rel)
    name = File.basename(rel).tr(' ', '-')
    mk_file("#{rel}/source/#{name}.docx")
    mk_file("#{rel}/source/images/foto.png")
    @root + rel
  end

  def mk_file(rel)
    p = @root + rel
    FileUtils.mkdir_p(p.dirname)
    FileUtils.touch(p)
    p
  end

  def run_sweep_with_stub(stub, name: 'run1')
    driver = SweepDriver.new(root: @root + 'pub', runner: stub, run_name: name)
    driver.run
    [driver, stub]
  end

  class StubRunner
    attr_reader :invocations

    def initialize(exits = {})
      @exits = exits
      @invocations = []
    end

    def call(task_env:, cwd:, task:)
      @invocations << { task: task, cwd: cwd.to_s, env: task_env }
      key = File.basename(cwd)
      @exits.key?(key) ? @exits[key] : 0
    end
  end

  def null_runner
    ->(_env:, _cwd:, _task:) { 0 }
  end
end
