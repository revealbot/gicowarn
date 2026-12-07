# gicowarn

Find merge conflicts between open pull requests **before** they reach the base branch.

## Problem

GitHub shows "This branch has conflicts" only when a pull request conflicts with its base branch.
GitHub does not show a conflict between two open pull requests.
You see that conflict only after the first pull request is merged.
Then the second author must resolve the conflict at the last moment, often during a deploy.

## Solution

`gicowarn` is a GitHub Action. It runs on a schedule (for example, every hour) and does these steps:

1. Get the list of open pull requests.
2. Put the pull requests into groups by base branch. Two pull requests can conflict only if they go into the same base branch.
3. For each pair in a group, run a test merge in memory:
   ```sh
   git merge-tree --write-tree --name-only <head-a> <head-b>
   ```
   This command does not change the working tree, the index, or any branch.
4. For each pull request that has conflicts, add one comment that lists:
   - the other pull requests that it conflicts with,
   - the conflicting files.
5. Update that comment on the next run. Remove it when the conflicts are gone.
6. Write a summary table to the workflow run page.

## Usage

Add `.github/workflows/gicowarn.yml` to your repository:

```yaml
name: gicowarn

on:
  schedule:
    - cron: "0 * * * *"   # every hour
  push:
    branches: [main]       # base branch changed, so conflicts can change
  workflow_dispatch:

permissions:
  contents: read
  pull-requests: write

concurrency:
  group: gicowarn
  cancel-in-progress: true

jobs:
  check:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
        with:
          fetch-depth: 0   # full history to find merge bases

      - uses: revealbot/gicowarn@v1
        with:
          github-token: ${{ secrets.GITHUB_TOKEN }}
```

### Inputs

| Input            | Default                 | Description                                                     |
|------------------|-------------------------|-----------------------------------------------------------------|
| `github-token`   | `${{ github.token }}`   | Token to read pull requests and write comments.                 |
| `base-branches`  | all                     | Comma-separated list of base branches to check.                 |
| `include-drafts` | `false`                 | Also check draft pull requests.                                 |
| `comment`        | `true`                  | Add comments to pull requests. If `false`, write only the summary. |
| `fail-on-conflict` | `false`               | Fail the job if there is at least one conflict.                 |
| `ruby-version`   | `3.3`                   | Ruby for `ruby/setup-ruby`. Use `none` to use the Ruby that is already on the runner. |

### Outputs

| Output           | Description                                       |
|------------------|---------------------------------------------------|
| `conflict-count` | Number of conflicting pairs.                      |
| `report`         | JSON list of conflicting pairs and their files.   |

## Example comment

> **gicowarn:** this pull request conflicts with other open pull requests.
>
> | Pull request | Files |
> |---|---|
> | #42 Add billing page | `app/models/user.rb`, `config/routes.rb` |
> | #57 Rename user fields | `app/models/user.rb` |
>
> Talk to the authors and agree on the merge order.

The comment has no timestamp. So when nothing changes, the text is the same and the action does not edit the comment.

## Local run

You can run the check on your machine without GitHub. Run it inside the repository that you want to check:

```sh
ruby path/to/gicowarn/bin/gicowarn --local origin/branch-a origin/branch-b origin/branch-c
```

Example output:

```
CONFLICT  origin/branch-a <-> origin/branch-b
          app/models/user.rb
ok        origin/branch-a <-> origin/branch-c
ok        origin/branch-b <-> origin/branch-c

1 conflicting pair.
```

Exit codes: `0` no conflicts, `1` conflicts, `2` a pair could not be checked or the arguments are wrong.

## Requirements

- Git 2.38 or newer (for `git merge-tree --write-tree`). GitHub-hosted runners have it.
- Ruby 3.2 or newer. The action installs Ruby 3.3 with `ruby/setup-ruby`. Only the standard library is used at run time.

## Limits

- `gicowarn` finds **text** conflicts only. It does not find **semantic** conflicts: for example, branch A renames a method and branch B adds a new call to the old name. Each branch builds alone, but the merged code fails. To find these, use a merge queue.
- The number of test merges grows as N×(N−1)/2 per base branch. For 50 open pull requests, this is 1225 merges. Each merge is in memory and fast, so this is usually acceptable.
- For pull requests from forks, the default `GITHUB_TOKEN` on a `schedule` run can write comments. On a `pull_request` run from a fork it cannot. For this reason, the recommended triggers are `schedule` and `push`.

## Development

```sh
bundle install
bundle exec rspec      # unit tests and an end-to-end test with real git
bundle exec rubocop
```

Design decisions are in [`docs/adr/`](docs/adr/).

## Project layout

```
action.yml                     # composite action definition
bin/gicowarn                    # entry point (GitHub mode and --local mode)
lib/gicowarn/
  action_run.rb                # connects all parts in GitHub mode
  pull_request_collector.rb    # open pull requests → eligible list + pairs
  pull_request_source.rb       # reads open pull requests from the GitHub API
  pair_planner.rb              # which pull requests and pairs to check
  ref_fetcher.rb               # fetches refs/pull/N/head
  pair_checker.rb              # runs git merge-tree for one pair
  conflict_scanner.rb          # checks all pairs, collects conflicts and failures
  comment_sync.rb              # brings each pull request comment in line with the result
  comment_publisher.rb         # creates, updates, deletes one comment
  comment_renderer.rb          # Markdown for the comment
  report_writer.rb             # step outputs, job summary, log
  summary_renderer.rb          # Markdown for the job summary
  github_client.rb             # minimal GitHub REST client
  local_run.rb                 # --local mode
spec/                          # RSpec specs
docs/adr/                      # design decisions
```
