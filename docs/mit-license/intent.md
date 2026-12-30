# Intent: license Roll Reviewer under MIT

| | |
|---|---|
| **Author / product owner** | Jackson |
| **Date** | 2026-12-29 |
| **Status** | Draft, written at the owner's request without a brainstorm. Accepted when merged. |
| **Repo** | `github.com/civil-labs/opencama-roll-reviewer` |

## Problem

This repo is public but has no license. Anyone can read the code on GitHub, but
nothing says they may use, change or share it. By default, copyright law reserves
those rights:

- **Offices and their vendors can't safely adopt it.** Many won't run or adapt
  software without a license.
- **Contributors don't know the terms** their work would be shared under.
- **It doesn't match its siblings.** Civil OS and OpenCAMA Model Runner are both
  MIT.

## Proposed outcome

1. **A `LICENSE` file at the root** holds the MIT license, with the same text and
   copyright line as Civil OS and Model Runner: `Copyright (c) 2026 Civil Labs LLC`.
2. **The README says so,** in a License section that links to the file.
3. **Every `package.json` has `"license": "MIT"`:** the root, both apps and
   `packages/contracts`.
4. **GitHub recognises it** and shows MIT on the repo's page.

## Affected users and systems

- **Anyone using or adapting the code** gets clear permission. They must keep the
  copyright and license notice.
- **The app and its deployments:** no change in behaviour.

## Constraints

- **The standard MIT text, unedited,** so that GitHub and license scanners
  recognise it.
- **It covers only our own code.** Dependencies, fonts, map data and other
  third-party material keep their own licenses.
- **It can't be taken back** for copies people already have.

## Success criteria

- GitHub's license API reports `MIT` for the repo.
- `LICENSE` is identical to the one in Civil OS.
- Any code or assets copied from elsewhere allow this, and keep their notices.

## Questions for the spec

- **Is a spec needed?** This may be small enough to go straight to one PR.
- **What happens to the third-party files in the repo?** `agents/hono/llms.txt`
  and `agents/zod/llms.txt` are those projects' docs, and
  `apps/frontend/src/assets` has React's and Vite's logos. Each is removed,
  linked to instead, or kept with its own notice.
- **Does Civil Labs own the rest?** Every commit so far is the owner's. Where
  `hero.png`, `icons.svg` and `favicon.svg` came from isn't recorded.
- **Do the published images need the notices?** The frontend and backend images
  include third-party packages, and have no license file for our code.

## Out of scope

- A license header in each source file.
- A contributor agreement.
- Changing any other repo's license.
