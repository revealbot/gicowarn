# frozen_string_literal: true

module Gicowarn
  # Runs one check in GitHub mode: collect, scan, sync comments, report.
  class ActionRun
    attr_reader :collector, :scanner, :comment_sync, :report_writer

    def initialize(collector:, scanner:, comment_sync:, report_writer:, fail_on_conflict:)
      @collector = collector
      @scanner = scanner
      @comment_sync = comment_sync
      @report_writer = report_writer
      @fail_on_conflict = fail_on_conflict
    end

    def self.build(config, log: WorkflowLog.new, runner: CommandRunner.new, transport: NetHttpTransport.new)
      client = GithubClient.new(token: config.token, api_url: config.api_url, transport: transport)
      new(
        collector: build_collector(config, client, runner),
        scanner: ConflictScanner.new(checker: PairChecker.new(runner: runner)),
        comment_sync: build_comment_sync(config, client, log),
        report_writer: build_report_writer(config, log),
        fail_on_conflict: config.fail_on_conflict
      )
    end

    def self.build_collector(config, client, runner)
      PullRequestCollector.new(
        source: PullRequestSource.new(client: client, repository: config.repository),
        planner: PairPlanner.new(base_branches: config.base_branches, include_drafts: config.include_drafts),
        fetcher: RefFetcher.new(runner: runner)
      )
    end

    def self.build_comment_sync(config, client, log)
      return unless config.comment

      publisher = CommentPublisher.new(client: client, repository: config.repository)
      CommentSync.new(publisher: publisher, renderer: CommentRenderer.new, log: log)
    end

    def self.build_report_writer(config, log)
      outputs = ActionOutputs.new(output_path: config.output_path, summary_path: config.summary_path)
      ReportWriter.new(outputs: outputs, summary_renderer: SummaryRenderer.new, log: log)
    end

    private_class_method :build_collector, :build_comment_sync, :build_report_writer

    # Returns the process exit code.
    def call
      plan = collector.collect
      result = scanner.scan(plan.pairs)
      comment_sync&.sync(plan.pull_requests, result)
      report_writer.write(plan, result)
      @fail_on_conflict && result.conflicts? ? 1 : 0
    end
  end
end
