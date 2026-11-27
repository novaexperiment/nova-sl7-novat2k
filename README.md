# nova-sl7-novat2k

Dockerfile for packaging the jointfit_novat2k repository and various glue
code into a container providing the NOvA likelihood evaluation for the NOvA-T2K
joint fit.

# Building the image

You may also use podman by simply replacing "docker" with "podman" throughout.

```bash
# Clone this repository
git clone git@github.com:novaexperiment/nova-sl7-novat2k.git
cd nova-sl7-novat2k

# Fetch the fitting code which we are packaging, among other things
# (--recurse-submodules also fetches its extern/OscLib and extern/nudock-schemas)
git clone -b feature/nudock_2024Ana --recurse-submodules git@github.com:novaexperiment/jointfit_novat2k

# Build the image (add --no-cache to pick up updated external repositories, e.g. NuDock)
docker build --platform linux/amd64 -t novat2k_test .
```

The image is built for `linux/amd64`, the architecture of the HPC clusters the
server runs on. On an x86 Linux machine the flag changes nothing; on an
Apple-silicon Mac, Docker builds and runs the image under emulation, which is
slower but gives the same image the clusters use. A native `linux/arm64` image
also builds, for faster local tests (build with `--platform linux/arm64`, run
the Docker scripts with `DOCKER_PLATFORM=linux/arm64`), but never push it.

On Linux, if your user ID is not 1000, also pass `--build-arg MYUID=$(id -u)`,
so that the container user `nova` can write to host directories mounted into
the container (e.g. `./output` of `run_fakedata_docker.sh`). Docker Desktop on
a Mac does not need this.

To upload the image to the registry:

```bash
docker tag novat2k_test ghcr.io/novaexperiment/nova-sl7-novat2k:latest
docker login ghcr.io
docker push ghcr.io/novaexperiment/nova-sl7-novat2k:latest
docker logout
```

Pushing to `ghcr.io/novaexperiment` needs write access to the packages of the
novaexperiment GitHub organisation. Without it, push to the registry of your
own GitHub account instead, preferably with a dated tag such as `2026-10-01`
so that a cluster job can pin the exact image:

```bash
docker tag novat2k_test ghcr.io/<github-user>/nova-sl7-novat2k:<tag>
docker login ghcr.io -u <github-user>   # password: a personal access token with write:packages
docker push ghcr.io/<github-user>/nova-sl7-novat2k:<tag>

# then, on the cluster
singularity pull image.sif docker://ghcr.io/<github-user>/nova-sl7-novat2k:<tag>
```

A newly pushed package is private: either make it public in its package
settings on GitHub, or pull with `singularity pull --docker-login ...`.

To make the Singularity image `image.sif` used by the scripts below:

```bash
# from the local Docker image, as a writable folder that you can easily edit
# (swap out the schemas, recompile the software etc.)
singularity build --sandbox image.sif docker-daemon://novat2k_test:latest

# or from the registry, e.g. on a cluster (or your own registry, see above)
singularity build image.sif docker://ghcr.io/novaexperiment/nova-sl7-novat2k:latest

# or via a file, e.g. to copy it to a machine without Docker
docker save novat2k_test -o img.tar
singularity build image.sif docker-archive://img.tar
```

# Fit inputs

The NOvA fit inputs are not in the image: the scripts below mount them into the
container at run time, the MC at `/jf_mc` and the data at `/jf_data`. They are
on CVMFS:

    /cvmfs/nova.osgstorage.org/analysis/novat2k/jf_2/fit_inputs/v0/
        jf_mc/                                   pred_fhc, pred_rhc and cosm .container.root
        jf_data_asimov0/ ... jf_data_asimov5/    data.container.root, one Asimov point each

The scripts use `jf_data_asimov5` by default. Other data can also be generated
in the running server with `/set_asimov_point`, see
[Server endpoints](#server-endpoints).

# Running with Singularity (Linux with CVMFS)

```bash
./run_container.sh                       # start the server
./run_client.sh                          # in a second terminal: test client
singularity shell --writable image.sif   # shell inside the image, e.g. to rebuild the software
./run_fakedata.sh image.sif [label] ...  # make a fake-data file, see the script header
```

# Running with Docker (any machine)

For machines without Singularity, e.g. a Mac. The scripts use the image
`novat2k_test` and take the fit inputs from CVMFS when it is mounted, otherwise
from local copies in `./data/jf_mc` and `./data/jf_data` (copy commands in the
header of `run_container_docker.sh`).

```bash
./run_container_docker.sh            # start the server, in the container nova_server

# in a second terminal, against the running server:
./run_client_docker.sh               # test client
./run_test_asimov_docker.sh          # /set_asimov_point
./run_test_nsi_docker.sh             # NSI parameters
./run_test_spectra_docker.sh         # /get_data_spectrum and /get_mc_spectrum
./run_test_get_parameters_docker.sh  # /get_parameters
./run_eval_docker.sh                 # chi2 at fixed points (eval_chisq.C), to compare with novasoft

# no server needed:
./run_fakedata_docker.sh [label] ... # make a fake-data file in ./output, see the script header
```

Each `run_test_*` script must end with `ALL CHECKS PASSED`. The tests connect
with the NuDock defaults (`localhost`, port 1234).

Optional environment variables:

| Variable | Default | Meaning |
|----------|---------|---------|
| `DOCKER_PLATFORM` | `linux/amd64` | must match the `--platform` of the build |
| `JF_MC_DIR`, `JF_DATA_DIR` | CVMFS if mounted, else `./data/jf_mc`, `./data/jf_data` | fit inputs on the host |
| `NUDOCK_SCHEMAS_DIR` | the schemas in the image | host directory of schemas to use instead, see [Schemas](#schemas) |
| `NUDOCK_COMM`, `NUDOCK_PORT` | `localhost`, `1234` | `localhost` or `unix` (socket `/tmp/nudock_<port>.sock`) and the port, for the server and `run_client_docker.sh` |
| `NUDOCK_VERBOSITY` | `info` | log level of the server and `run_client_docker.sh`: `error`, `warning`, `info` or `debug` |

# Server endpoints

The server (`jointfit_novat2k/CAFAna/run.C`) registers eight JSON-over-HTTP
endpoints (schemas: see [Schemas](#schemas) below):

| Endpoint | Request | Response |
|----------|---------|----------|
| `/ping` | string | `"pong"` |
| `/set_parameters` | `{osc_pars: {...}, sys_pars: {...}}` (NSI keys optional, see below) | status object |
| `/log_likelihood` | string (ignored) | `{log_likelihood, duration_us}` |
| `/get_parameter_names` | string (ignored) | `{osc_pars: [...], sys_pars: [...]}` |
| `/get_parameters` | string (ignored) | `{osc_pars: {name: value}, sys_pars: {name: value}, duration_us}`, the current values |
| `/set_asimov_point` | string: `"asimov"` (or empty), `"poisson"`, `"reset"` | status string |
| `/get_data_spectrum` | string (ignored) | data spectrum of every sample, see [Spectra](#spectra) |
| `/get_mc_spectrum` | string (ignored) | expected spectrum of every sample at the current parameters, see [Spectra](#spectra) |

Systematic shifts not listed in a `/set_parameters` request keep their previous
value (unlike the NSI parameters, which are reset to 0).

`/get_parameters` returns the values the next `/log_likelihood` will use, read
back from the server. It lists every name of `/get_parameter_names`:
systematics that are not shifted are 0, and so are all oscillation parameters
before the first `/set_parameters`. Keys that `/set_parameters` ignored are
not listed, and the reply can be sent back to `/set_parameters` as it is.

`/set_asimov_point` generates Asimov fake data **on the fly** — the in-server
equivalent of a `make_fakedata.C` output file, without restarting the server.
The client first sends the desired Asimov point via `/set_parameters`; calling
`/set_asimov_point` then snapshots those parameters, and the data spectra are
regenerated from them (prediction + cosmics, at the original data POT /
livetime) at the next `/log_likelihood` (or `/get_data_spectrum`) call. Modes:

- `"asimov"` (or `""`): Asimov data at the snapshotted parameters
- `"poisson"`: same, plus Poisson fluctuations (mock data; unseeded, differs every time)
- `"reset"`: restore the original data loaded from `/jf_data`

## Spectra

`/get_data_spectrum` and `/get_mc_spectrum` return, for every sample, the two
spectra the likelihood compares:

- data: the loaded data file, or the Asimov/mock data after `/set_asimov_point`
- MC: the expectation at the current `/set_parameters` point, i.e. the
  (systematically shifted) beam prediction plus cosmics, at the data exposure

so the χ² can be recomputed from them bin by bin (CAFAna's Poisson likelihood,
`LogLikelihood()` in `CAFAna/Core/Utilities.cxx`). The request string is not
used yet (all samples are returned). The reply follows the shared schema:
`sample_names`, plus per sample `dimensions` (always 1 for NOvA),
`axis_titles`, `bin_edges` (a single edge list) and `bin_values` (one value per
bin, no under/overflow).

| Samples | Bins |
|---------|------|
| `numu_fhc_1`..`numu_fhc_4`, `numu_rhc_1`..`numu_rhc_4` | 22 bins of reconstructed neutrino energy, 0–5 GeV, variable width |
| `nueLowE_fhc` | 4 bins of reconstructed nue energy, 0–2 GeV |
| `nue_fhc`, `nue_rhc` | 23 analysis bins, see below |

The `nue_fhc`/`nue_rhc` axis is NOvA's flattened analysis-bin index (it
matches `kNue2024AxisMergedPeripheral` in novasoft's
`3FlavorAna/Cuts/NueCuts2024.cxx`): bin = 9 × class + ⌊E / 0.5 GeV⌋, with
class 0 = low-CVN core and 1 = high-CVN core, and all peripheral events in
bin 20.

| Bins | Content |
|------|---------|
| 0–8 | low-CVN core, reconstructed energy 0–4.5 GeV in 0.5 GeV steps |
| 9–17 | high-CVN core, same energy steps |
| 20 | peripheral |
| 18, 19, 21, 22 | always empty |

In the current input files only bins 2–7, 11–16 (core, 1–4 GeV) and 20 are
non-empty. Whether to expose these samples as 2D (energy × CVN class) instead
is an open question for the shared schema.

Test against a running Docker server with `./run_test_spectra_docker.sh`
(expect `ALL CHECKS PASSED`).

## Schemas

The request/response schemas are the common NOvA-T2K ones from
[nova-t2k/nudock-schemas](https://github.com/nova-t2k/nudock-schemas), checked
out as the `extern/nudock-schemas` git submodule of `jointfit_novat2k`. They are
therefore pinned to the commit recorded there, and baked into the image at
`/nova/jointfit_novat2k/extern/nudock-schemas/schemas`. NuDock's own bundled
schemas (`/nova/jointfit_novat2k/include/nudock/schemas`) are not used.

The server validates every request and response against them; a validation
failure makes NuDock reply with HTTP 400 **and stop the server**. The server
implements every schema in the repo, including the optional
`get_parameters`. `get_data_spectrum` / `get_mc_spectrum` follow the current
versions of their schemas, which are still marked "to be confirmed".

To move to a newer version of the schemas:

    git -C jointfit_novat2k/extern/nudock-schemas fetch
    git -C jointfit_novat2k/extern/nudock-schemas checkout <commit or tag>
    # rebuild the image, run the tests, then record the new pointer
    git -C jointfit_novat2k add extern/nudock-schemas

To try out schema changes without rebuilding, point the server at another
directory with `NUDOCK_SCHEMAS_DIR` (a path inside the container). With
`run_container_docker.sh` it is instead a host directory, which the script
mounts into the container:

    NUDOCK_SCHEMAS_DIR=../nudock-schemas/schemas ./run_container_docker.sh

## Non-standard interactions (NSI)

The server oscillates with `OscCalcPMNS_NSI` (OscLib), wrapped as
`OscCalcPMNS_NSIHashed` (`jointfit_novat2k/CAFAna/Experiment/`) so that
CAFAna's oscillated-spectrum caches also key on the NSI parameters. Besides the
six standard parameters, `osc_pars` accepts nine **optional** NSI keys, all
defaulting to 0 (standard three-flavour oscillations, bit-identical to the
previous `OscCalcPMNSOpt` server):

| Key | Meaning |
|-----|---------|
| `Eps_ee`, `Eps_mumu`, `Eps_tautau` | real diagonal ε |
| `Eps_emu`, `Eps_etau`, `Eps_mutau` | modulus of the off-diagonal ε |
| `Delta_emu`, `Delta_etau`, `Delta_mutau` | phase of the off-diagonal ε (radians) |

Every NSI key is reset to 0 on each `/set_parameters` call that omits it, so
clients that never send them are unaffected. `/set_asimov_point` snapshots the
NSI values too, so NSI Asimov data can be generated on the fly.

The shared `set_parameters` schema requires the six standard parameters but
accepts any other numeric `osc_pars` key, so it does not catch a mistyped NSI
key. The server ignores `osc_pars` and `sys_pars` keys it does not use
(`/get_parameter_names` lists the ones it does), lists them in every reply's
status, and prints a warning in its log (once per key for `osc_pars`):

    {"status": "Parameters set with warnings: ignored osc_pars [Eps_mumuu]; ignored sys_pars [not_a_syst]"}

Without ignored keys the status is `"Parameters set successfully"`. The status
is free-form text because the shared schema allows no other reply fields.

Test against a running Docker server with `./run_test_nsi_docker.sh` (expect
`ALL CHECKS PASSED`).

