# GitHub setup

One-time settings the repository needs, outside the code, for CI, image
publishing and releases to work. Only a repository or organization admin can make
them. They match Record Keeper's.

## 1. Release App and its credentials

Do this before merging the PR that adds the workflows: `release-please.yml` runs
on every push to `main` and fails without it.

Tags created with the default `GITHUB_TOKEN` don't trigger other workflows, so
release-please signs in as a GitHub App, which lets a release tag start
`images.yml`.

- [ ] Give the `civil-labs-release` GitHub App access to this repository.
- [ ] Share these organization-level Actions credentials with this repository:

  | Name | Kind |
  |---|---|
  | `RELEASE_PLEASE_APP_ID` | Organization **variable** |
  | `RELEASE_PLEASE_PRIVATE_KEY` | Organization **secret** |

  To check, each of these should print its name:

  ```sh
  gh api repos/civil-labs/opencama-roll-reviewer/actions/organization-variables --jq '.variables[].name'
  gh api repos/civil-labs/opencama-roll-reviewer/actions/organization-secrets --jq '.secrets[].name'
  ```

## 2. Customer terms

The organization secret `CUSTOMER_DENYLIST` must be shared with this repository.
It holds terms that must never appear in a public repository, one per line. CI
prints only the names of files that match, never the terms. Without the secret,
the check passes with a warning.

## 3. Merge settings

- [ ] Allow squash merging only, with the PR's title as the commit message.
  release-please reads the title as a conventional commit.

  ```sh
  gh api -X PATCH repos/civil-labs/opencama-roll-reviewer \
    -F allow_squash_merge=true -F allow_merge_commit=false -F allow_rebase_merge=false \
    -f squash_merge_commit_title=PR_TITLE -f squash_merge_commit_message=BLANK
  ```

## 4. Branch rules

[`.github/rulesets/main.json`](../.github/rulesets/main.json) holds the "Main
Squash Only" rules for `main`. GitHub doesn't apply the file by itself, so change
both together.

- [ ] Once the workflows are on `main`, update the live ruleset from the file:

  ```sh
  id=$(gh api repos/civil-labs/opencama-roll-reviewer/rulesets \
    --jq '.[] | select(.name == "Main Squash Only").id')
  gh api -X PUT "repos/civil-labs/opencama-roll-reviewer/rulesets/$id" \
    --input .github/rulesets/main.json
  ```

These checks must pass:

| Check | What |
|---|---|
| `check` | Lint, tests and build, which includes typechecking |
| `image` | Both images build and pass their own `image-test.sh` |
| `No customer-specific data` | No tracked file holds a term from `CUSTOMER_DENYLIST` |
| `conventional-title` | The PR's title is a conventional commit |

A PR opened before the workflows reached `main` doesn't have these checks. Update
its branch from `main` to run them.

## 5. GitHub Container Registry

`images.yml` publishes
`ghcr.io/civil-labs/opencama-roll-reviewer/{frontend,backend}`. After its first
run, in each package's **Package settings**:

- [ ] Set the visibility to **public**, so deployments can pull it anonymously.
- [ ] Under **Manage Actions access**, check that this repository has **Write**.

`main` publishes `:sha-<first 7 of the commit>`, and a release adds `:vX.Y.Z` to
the same image. There is no `:latest`.

## 6. Release image missing

A `v*` tag doesn't build images. Its `promote` jobs wait for the ones `main` built
for the same commit, and fail if one never appears, or if `:vX.Y.Z` already points
at a different image.

1. Re-run the failed `main` Images run for the tagged commit, and wait for it.
2. On the tag's Images run, choose **Re-run failed jobs**.
