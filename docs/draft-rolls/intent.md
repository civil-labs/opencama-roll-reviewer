# Intent: draft rolls built on one frozen dataset

| | |
|---|---|
| **Author / product owner** | Jackson |
| **Date** | 2026-12-22 |
| **Status** | Draft, written at the owner's request. Accepted when merged. |
| **Repo** | `github.com/civil-labs/opencama-roll-reviewer` |
| **Part of** | civil-os's [assessment workflow](https://github.com/civil-labs/civil-os/blob/main/docs/assessment-workflow/intent.md) |
| **Depends on** | In civil-os: [modeling datasets](https://github.com/civil-labs/civil-os/blob/main/docs/modeling-datasets/spec.md), [modeling runs](https://github.com/civil-labs/civil-os/blob/main/docs/modeling-runs/intent.md), [cost estimates](https://github.com/civil-labs/civil-os/blob/main/docs/cost-estimates/intent.md), [valuation provenance](https://github.com/civil-labs/civil-os/blob/main/docs/valuation-provenance/intent.md), [valuation certification](https://github.com/civil-labs/civil-os/blob/main/docs/valuation-certification/intent.md). None is built yet. |

## Problem

Roll Reviewer is where an assessment office turns model results into an
assessment period's roll. Reviewers compare several modeling runs and cost
estimates, decide which value applies to each parcel and improvement, and
push the finished roll to civil-os. Today it has sign-in, authorization and
a basemap, and none of that work:

- **It has nowhere to keep a draft.** Its only store is Valkey, which holds
  sessions. civil-os deliberately doesn't hold drafts: they stay in Roll
  Reviewer until certified.
- **It can't take in model results.** civil-os hands out datasets and runs
  as Parquet files behind signed URLs that last 15 minutes. A dataset for a
  million parcels is estimated at about 1 GB compressed and 10 million
  rows, which is too much to load into a browser tab, or whole into the
  backend's memory.
- **Nothing says what a draft is based on.** If parcels or characteristics
  could change during review, or differ between two runs, reviewers would
  compare values that aren't comparable, on a map that doesn't match them.

## Decisions already made

By the owner, 2026-12-22:

- **Roll Reviewer is a shared, multi-user app with its own PostGIS
  database.**
- **One roll, one dataset.** Every modeling run used for a roll comes from
  the same civil-os dataset. That dataset is the roll's frozen
  characteristics, as of the assessment date. The map draws from it too.

The second settles three problems at once: runs always describe the same
parcels, the map always matches the values, and later splits, sales and
corrections in civil-os don't change a draft under review.

## Proposed outcome

### 1. A draft roll names its dataset

- Creating a draft roll means choosing one civil-os dataset for it. The
  draft keeps the **dataset's ID**, not just its assessment date: two
  datasets with the same date can differ, because a record may have been
  corrected between them, and civil-os makes a new dataset on every request.
- The dataset is **pinned** in civil-os while the draft uses it, so
  retention can't remove it
  ([dataset retention](https://github.com/civil-labs/civil-os/blob/main/docs/modeling-dataset-retention/intent.md)).
- Only runs that name the draft's dataset are offered, and importing any
  other is refused, with the reason. The same rule covers cost estimate
  sets and land table sets, whose values a roll can also use.

### 2. The backend imports files into PostGIS

- A user picks what to import. A **background worker**, not a web request,
  downloads each file, checks it against its checksum, and loads it in
  batches, so memory use doesn't grow with the size of the jurisdiction.
- An import is **all or nothing**: reviewers see it once every file has
  loaded, and a failed import leaves nothing visible and can be retried.
  Users can see its progress, and why it failed.
- Imported data is **read-only**, keyed by its civil-os ID and stored once,
  however many drafts use it. Removing an import that no draft uses is
  quick and doesn't disturb the others.
- **Only what review needs is loaded.** A dataset holds several versions of
  some records, for sales that happened before the assessment date. For the
  roll's own parcels and improvements, the version in effect on the
  dataset's legal date is the one to use. SHAP contributions stay in
  civil-os at first: one value per parcel, feature and run is far more data
  than the rest combined.

### 3. The browser gets only what it shows

The browser never handles the files. It asks the backend for map tiles,
pages of rows, one parcel's details, or summaries. Parcels on the map come
from the draft's dataset, not from civil-os's live tiles. The basemap stays
as it is.

### 4. Choices are rules with exceptions

- A reviewer chooses sources with **rules** ("use run A in this
  neighborhood") and **exceptions** ("use the cost estimate for this
  improvement"). Both record who made them and when.
- Rules and exceptions resolve to one value and one source for each parcel
  and improvement value, in an order of precedence that reviewers can see.
- Sources are the kinds civil-os's provenance intent defines: a run, a land
  table set, a cost estimate set, derived, or manual with a reason.
- Parcels no rule covers, or whose chosen source has no value for them, are
  listed as unresolved.
- Two reviewers changing the same choice can't silently overwrite each
  other: the later save is refused and shown what changed.

### 5. Mistakes in the frozen data have a way out

A wrong characteristic, such as a house recorded at ten times its size, was
wrong on the assessment date too, so freezing the data keeps the mistake.
Review is where such errors come to light.

- **A few errors:** the record is corrected in civil-os, and the reviewer
  sets the value by hand with a reason. The draft keeps its dataset.
- **Widespread errors:** the records are corrected, a new dataset is made
  for the same assessment date, and the models are run again. A user then
  **replaces the draft's dataset**, deliberately. Rules and other review
  work carry over, and the parcels whose data or values changed are listed
  for another look. This can come after the first release.

A draft's dataset never changes by itself.

### 6. The finished roll is pushed to civil-os

The resolved values and their sources are uploaded as one file and
certified by civil-os. Roll Reviewer shows civil-os's reasons if it rejects
the roll. After certification the draft is read-only.

## First slice

**One dataset and one run, imported and shown on the map**, with a parcel's
characteristics and predicted value on click. It exercises streaming,
storage, geometry and tiles before any review features are built. The
dataset import can start first, since the format of a run's files isn't
specified yet.

## Affected users and systems

- **Reviewers** choose sources and set values. **Modelers** must build every
  run for a roll from the office's chosen dataset.
- **Roll Reviewer** gains a PostGIS database, a background worker and
  migrations, in local compose and in deployment.
- **civil-os** needs changes of its own, made in its repo:
  - its workflow, provenance and certification intents state the
    one-dataset rule, and certification rejects a roll whose sources cite
    different datasets;
  - datasets can be pinned.

## Constraints

- **Imports follow civil-os's formats.** Roll Reviewer checks a dataset's
  major schema version and refuses one it doesn't know. It has no
  converters for particular modeling tools.
- **Authorization stays with OPA**, for imports, choices, replacing a
  dataset and certification alike.
- **Review work is what backups protect.** Imports can be downloaded again;
  drafts, choices and reasons can't. They may also be public records, so
  they need a retention rule the assessment office controls.
- **Assessment periods aren't assumed to be years.**
- **Synthetic data only**, in fixtures, examples and docs.

## Success criteria

- Importing a synthetic dataset of 250,000 parcels keeps the worker's
  memory under a bound set in the spec, and about level with a small one's.
- An import that fails partway, or a file with a wrong checksum, leaves
  nothing visible to reviewers, and a retry succeeds.
- A run built from another dataset can't be imported into a draft, even one
  with the same assessment date.
- Correcting or splitting a parcel in civil-os after the dataset was made
  changes nothing in the draft or on its map.
- A parcel with several versions in the dataset shows the one in effect on
  the legal date.
- With a rule for a neighborhood and an exception for one parcel in it,
  every parcel resolves to the expected value and source.
- Two reviewers saving the same choice: the second is told, and neither
  change is lost silently.
- A finished synthetic roll is certified by civil-os with a source for each
  value.

## Open questions (carry into the specs)

- **Splitting the work.** This is likely several specs: import and storage,
  the map, choices, then certification.
- **Who the worker is to civil-os.** An import can outlast a user's access
  token. Does the worker use the user's refreshed token, or a machine client
  of its own? If its own, how is the user's right to that data checked?
- **Choosing the office's dataset.** Is it enough that the draft names one,
  or should civil-os mark a dataset as the one for an assessment period, so
  modelers know which to use before a draft exists?
- **Inputs to runs.** Must the neighborhood, land table and enrichment sets
  a run used also come from the roll's dataset, or only the sources whose
  values the roll takes?
- **Rule precedence.** What can a rule cover (neighborhood, model group,
  land use, a drawn polygon), and which wins when two overlap?
- **Several drafts.** Can an assessment period have more than one draft at
  once, for comparison?
- **Splitting values.** Runs value whole parcels, and the roll holds a value
  per improvement. Does Roll Reviewer divide them, or civil-os? The
  provenance intent asks this too.
- **Map tiles.** Made by PostGIS through the backend, or by a tile server?
- **Running without civil-os.** `agents/APP.md` says the app can run
  standalone. Are imports then uploaded files in the same formats, or is
  this feature only for use with civil-os?
- **Personal details.** Datasets leave out owner names but include addresses
  and sale prices. Does anything need hiding from some reviewers?

## Out of scope

- Tickets, comments and issue polygons, beyond carrying them over when a
  dataset is replaced.
- Running models, drawing neighborhoods, or building comparable grids.
- Showing SHAP contributions.
- Appeals and other corrections after certification.
- civil-os's own changes, listed above.
