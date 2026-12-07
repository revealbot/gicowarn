# ADR-0001: Detect conflicts between open pull requests

- Status: accepted
- Date: 2026-12-03

## Context

GitHub shows a conflict between a pull request and its base branch. It does not show a conflict between two
open pull requests. The team sees that conflict only after the first pull request is merged, often during a deploy.

We want a GitHub Action that finds these conflicts early and tells the authors.

## Decision

### 1. Test merge with `git merge-tree`

For each pair of open pull requests, run:

```sh
git merge-tree --write-tree --name-only --no-messages -z <head-sha-a> <head-sha-b>
```

- The merge is done in memory. The working tree, the index and the branches do not change.
- `-z` separates the names with NUL, so file names with spaces or new lines are safe.
- We read the result from the exit code **and** stdout:

| Exit code | stdout                  | Meaning                                  |
|-----------|-------------------------|------------------------------------------|
| 0         | `<tree>\0`              | clean merge                              |
| 1         | `<tree>\0<file>\0...`   | conflict, files listed                   |
| 1         | empty                   | error (for example, a ref is not found)  |
| other     | any                     | error (for example, unrelated histories) |

We checked this table with Git 2.55. A bad ref and a conflict have the same exit code, so stdout is necessary.
We do not parse stderr, because its text depends on the locale.

### 2. Pairs only inside one base branch

Two pull requests can conflict in practice only if they merge into the same base branch.
We put the pull requests into groups by base branch and check pairs inside each group only.
Draft pull requests are skipped by default (input `include-drafts`).

### 3. Get pull request commits with one `git fetch`

`actions/checkout` does not fetch pull request heads. We fetch them with explicit refspecs
`+refs/pull/<n>/head:refs/gicowarn/pull/<n>`, in batches of 100. We do not fetch `refs/pull/*`, because that
includes all closed pull requests too. `merge-tree` then uses the head SHA from the API.

The checkout must use `fetch-depth: 0`. A shallow clone has no merge base.

### 4. One comment per pull request

The comment starts with the hidden marker `<!-- gicowarn -->`. On each run, for each checked pull request:

- conflicts and no comment → create a comment;
- conflicts and a different comment → update it;
- conflicts and the same comment → do nothing;
- no conflicts and a comment → delete it.

The comment has no timestamp. If it had one, the action would edit every comment on every run.

### 5. Ruby, standard library only

- Ruby is the team's main script language.
- Only the standard library is used at run time (`net/http`, `json`, `open3`). So the action needs no
  `bundle install` on the runner.
- The action installs Ruby 3.3 with `ruby/setup-ruby`. The code must work with Ruby 3.2+ (no `it` block
  parameter).
- Dev tools (RSpec, RuboCop) are in the `Gemfile` and are not used at run time.

### 6. Composite action

A composite action starts faster than a Docker action and is easy to read. `action.yml` passes the inputs to
`bin/gicowarn` as `GICOWARN_*` environment variables.

### 7. Small classes with injected dependencies

| Class                | Responsibility                                          |
|----------------------|---------------------------------------------------------|
| `CommandRunner`        | Run a command without a shell, return stdout, stderr, exit code |
| `PairChecker`          | Run `merge-tree` for two commits, return `MergeCheck`   |
| `PairPlanner`          | Decide which pull requests and pairs to check           |
| `PullRequestCollector` | Read, filter and fetch pull requests; return `CheckPlan` |
| `ConflictScanner`      | Check all pairs, collect conflicts and failures         |
| `RefFetcher`           | Fetch pull request heads                                |
| `GithubClient`         | Minimal REST client (pagination, errors)                |
| `NetHttpTransport`     | Send HTTP requests (replaced by a fake in tests)        |
| `PullRequestSource`    | Read open pull requests                                 |
| `CommentSync`          | Bring each pull request comment in line with the result |
| `CommentRenderer`      | Markdown comment for one pull request                   |
| `CommentPublisher`     | Create, update, delete the comment                      |
| `ReportWriter`         | Step outputs, job summary, log lines                    |
| `SummaryRenderer`      | Markdown for the job summary                            |
| `ActionConfig`         | Read and check the inputs                               |
| `ActionOutputs`        | Write `$GITHUB_OUTPUT` and `$GITHUB_STEP_SUMMARY`       |
| `WorkflowLog`          | Log lines and `::warning::` / `::error::` annotations   |
| `ActionRun`            | Connect all parts in GitHub mode                        |
| `LocalRun`             | Check given refs on a local machine                     |

Each class gets its dependencies in the constructor, so the tests can use fakes. `ActionRun.build` also accepts
`runner:` and `transport:`, so the end-to-end spec uses real git with fake HTTP.

`ActionRun` has only four collaborators (collect, scan, sync comments, report). We split it into
`PullRequestCollector`, `CommentSync` and `ReportWriter` when it grew to eleven constructor parameters.

### 8. Exit codes

| Code | GitHub mode                                         | `--local` mode                    |
|------|-----------------------------------------------------|-----------------------------------|
| 0    | done (conflicts too, unless `fail-on-conflict`)     | no conflicts                      |
| 1    | conflicts and `fail-on-conflict: true`              | conflicts                         |
| 2    | bad input, fetch error or API error on reading      | a pair not checked, or bad usage  |

An API error while writing one comment is only a warning. Other pull requests still get their comments.

## Consequences

- Text conflicts are found. Semantic conflicts are not found (see README, "Limits").
- The number of test merges is N×(N−1)/2 per base branch. Each merge is fast, so this is acceptable for
  tens of open pull requests.
- The action makes one API call per checked pull request to read comments. For 100 pull requests, this is
  about 100 calls per run, far below the token limit.
- A check error (for example, unrelated histories) does not stop the run. The action shows a warning and puts
  the pair in the job summary.
