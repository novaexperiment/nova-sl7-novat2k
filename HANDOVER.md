# Handover: NOvA likelihood server for the NOvA-T2K joint fit

State as of 2026-12-02. Delete this file (or move what is left into the PR
description) when merging `feature/nudock`.

## Where things stand

| What | State |
|------|-------|
| nova-sl7-novat2k | branch `feature/nudock`, 20 commits ahead of `master` (last changed 2023-03-14), pushed, not merged |
| jointfit_novat2k | branch `feature/nudock_2024Ana`, 61 commits after the last tag `v7_pvalue`, pushed, not merged |
| OscLib (`jointfit_novat2k/extern/OscLib`) | v1.3.0, the newest tag; nothing to do |
| Schemas (`jointfit_novat2k/extern/nudock-schemas`) | 8ec325f = `main` of nova-t2k/nudock-schemas, which has no tags |
| NuDock | the Dockerfile pins `NUDOCK_REF=e97d713`, a commit from before v0.0.3 (see the to-dos) |
| novasoft validation macros | novaexperiment/novasoft branch `feature/tbezerra_NovaServerValidation`, not merged (see `jointfit_novat2k/validation/README.md`) |

Documentation: `README.md` (build, run, endpoints, schemas, NSI) and
`jointfit_novat2k/validation/README.md` (server vs. novasoft checks).

## To-do

### 1. Get started

- [ ] Clone both branches, build the image and run the four endpoint tests (see
      README "Running with Docker"). Each `run_test_*_docker.sh` must end with
      `ALL CHECKS PASSED`. This is the baseline for everything below.

### 2. Before merging

- [ ] **Raise the open schema questions with T2K.** Open issues in
      nova-t2k/nudock-schemas: one for each question listed at the end, and one
      asking for a tag (none exists yet).
- [ ] **Pin the schemas to a tag.** Once the tag exists, pin
      `jointfit_novat2k/extern/nudock-schemas` to it and rerun the tests.
- [ ] **Decide whether to merge the novasoft validation branch.** The
      novasoft-side validation macros (`ValidateChiSq2024.C`, `ParamScan2024.C`,
      `NSIScan2024.C`, `RandomThrows2024.C`, `DumpPrediction2024.C`) exist
      only on novaexperiment/novasoft `feature/tbezerra_NovaServerValidation`
      (commit 4faa364e86). A PR to novasoft `main` would stop them depending on
      a personal branch. If it is merged, update the pointer in
      `jointfit_novat2k/validation/README.md`.

### 3. Merge and release

- [ ] **jointfit_novat2k:** open a PR `feature/nudock_2024Ana` → `master`,
      merge it and tag it. The last tag is `v7_pvalue`. The image's `run.sh`
      prints `git describe --tags`, so the tag names the server version in
      every log.
- [ ] **nova-sl7-novat2k:** in `README.md`, change the clone command
      (`git clone -b feature/nudock_2024Ana ...`) to the new jointfit tag. Then
      open a PR `feature/nudock` → `master` and merge it.
- [ ] **Push the image** to `ghcr.io/novaexperiment/nova-sl7-novat2k` (README
      "Building the image"). This needs write access to the novaexperiment
      packages.

### 4. Independent of the merge

- [ ] **Move NuDock to v0.0.3.** It is the first tag with the verbosity option
      the server uses.
      - Rename `VerbosityLevel::ERROR/WARNING/INFO/DEBUG` to
        `Error/Warning/Info/Debug` in `jointfit_novat2k/CAFAna/run.C` and
        `run_client.C`. v0.0.3 made it an `enum class`; nothing else in the
        API changed.
      - Set `ARG NUDOCK_REF=v0.0.3` in the Dockerfile and update its comment.
      - Add a README line saying which NuDock version clients need.
      - **Coordinate first:** NuDock requires the client and server versions
        to match exactly (0.0.2 → 0.0.3). All clients (T2K/MaCh3, external
        minimisers) must rebuild against v0.0.3 at the same time.
      - Test: rebuild and rerun the four tests. NuDock log lines now start
        with `[INFO]`, `[WARNING]`, etc.
- [ ] **Smaller log for unknown systematics.** `NOvALLAdaptor::SetParameters`
      warns about an unknown `sys_pars` key on every call. Unknown `osc_pars`
      keys are warned about once per key (`fIgnoredOscPars`). Do the same for
      systematics: a minimiser that sends a T2K-only systematic floods the
      server log. The reply's `status` keeps listing them on every call.

## Open questions on the shared schemas

These came up while implementing the nova-t2k/nudock-schemas endpoints. They
need agreement with T2K before any code changes, ideally as issues in that
repo.

- `set_parameters`: `osc_pars` is not `required` at request level, so a request
  without it passes validation and then fails in the server.
- `set_parameters` reply: only a free-form `status` string is allowed. Should
  it get an optional structured field (e.g. `ignored_pars`) for keys the
  server ignores?
- `set_parameters`: `sys_pars` left out of a request keep their previous shift
  (NSI parameters reset to 0). Is that the intended behaviour?
- Spectra schemas (`get_data_spectrum`, `get_mc_spectrum`) are still marked
  "to be confirmed":
  - What does the request string mean?
  - In what order are 2D `bin_values` stored?
  - Is `bin_vertices` a list of corner points or per-axis `[lo, hi]`?
  - `duration_us` is not allowed in the reply.
  - Should NOvA's nue samples become 2D (energy × CVN class)? Today they are a
    flattened 23-bin index, see README "Spectra".
