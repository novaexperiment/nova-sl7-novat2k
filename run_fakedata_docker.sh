#!/bin/bash
# Runs make_fakedata.C inside a fresh container instance.
# Output .root file is written to ./output/ on the host.
#
# Usage:
#   ./run_fakedata_docker.sh                                    # asimov5 (default)
#   ./run_fakedata_docker.sh asimov1                            # named Asimov point
#   ./run_fakedata_docker.sh custom false 2.509e-3 0.528 1.49   # custom osc parameters
#
# Named Asimov points: asimov0 .. asimov5
# Custom args:         <dmsq32>  <sin2th23>  <dcp_pi>
#   dmsq32   : Δm²₃₂ in eV² (negative for IH, e.g. -2.45e-3)
#   sin2th23 : sin²θ₂₃ (e.g. 0.528)
#   dcp_pi   : δ_CP / π  (e.g. 1.49)

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
DOCKER_PLATFORM="${DOCKER_PLATFORM:-linux/amd64}"   # see run_container_docker.sh

# MC inputs: CVMFS if mounted, else ./data/jf_mc; JF_MC_DIR overrides
DEFAULT_MC=/cvmfs/nova.osgstorage.org/analysis/novat2k/jf_2/fit_inputs/v0/jf_mc
[ -d "${DEFAULT_MC}" ] || DEFAULT_MC="${SCRIPT_DIR}/data/jf_mc"
JF_MC_DIR="${JF_MC_DIR:-${DEFAULT_MC}}"
[ -d "${JF_MC_DIR}" ] || { echo "Missing MC inputs: ${JF_MC_DIR} (see run_container_docker.sh)"; exit 1; }
JF_MC_DIR="$(cd "${JF_MC_DIR}" && pwd)"

LABEL="${1:-asimov5}"
FAKEORMOCK="${2:-false}"
DMSQ32="${3:-2.44e-3}"
SIN2TH23="${4:-0.55}"
DCP_PI="${5:-0.87}"

mkdir -p "${SCRIPT_DIR}/output"

docker run --rm \
  --platform "${DOCKER_PLATFORM}" \
  -e JOINTFIT_DIR=/nova/jointfit_novat2k \
  -v "${JF_MC_DIR}:/jf_mc" \
  -v "${SCRIPT_DIR}/output:/output" \
  -v "${SCRIPT_DIR}/jointfit_novat2k/CAFAna/make_fakedata.C:/nova/jointfit_novat2k/CAFAna/make_fakedata.C" \
  novat2k_test bash -c \
    "cd /output && root -l -b -q \
      \$JOINTFIT_DIR/CAFAna/load_libs.C \
      \"\$JOINTFIT_DIR/CAFAna/make_fakedata.C++(\\\"${LABEL}\\\", ${FAKEORMOCK}, ${DMSQ32}, ${SIN2TH23}, ${DCP_PI})\""
