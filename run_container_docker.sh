#!/bin/bash
# Docker alternative to run_container.sh (Singularity), for any machine with
# Docker (Linux, Intel or Apple-silicon Mac). Starts the NOvA likelihood server.
#
# Fit inputs come from CVMFS when it is mounted on this machine, otherwise from
# local copies in ./data, which must be fetched first:
#   mkdir -p data/jf_mc data/jf_data
#   scp user@server:/cvmfs/.../jf_mc/pred_fhc.container.root  data/jf_mc/
#   scp user@server:/cvmfs/.../jf_mc/pred_rhc.container.root  data/jf_mc/
#   scp user@server:/cvmfs/.../jf_mc/cosm.container.root      data/jf_mc/
#   scp user@server:/cvmfs/.../jf_data_asimov5/data.container.root data/jf_data/
# JF_MC_DIR / JF_DATA_DIR override either choice.
#
# DOCKER_PLATFORM (default linux/amd64, the architecture of the HPC clusters)
# must match the --platform the image was built with. On Apple silicon amd64
# runs under emulation; build and run with DOCKER_PLATFORM=linux/arm64 for native.

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
DOCKER_PLATFORM="${DOCKER_PLATFORM:-linux/amd64}"

CVMFS_INPUTS=/cvmfs/nova.osgstorage.org/analysis/novat2k/jf_2/fit_inputs/v0
if [ -d "${CVMFS_INPUTS}" ]; then
  JF_MC_DIR="${JF_MC_DIR:-${CVMFS_INPUTS}/jf_mc}"
  JF_DATA_DIR="${JF_DATA_DIR:-${CVMFS_INPUTS}/jf_data_asimov5}"
else
  JF_MC_DIR="${JF_MC_DIR:-${SCRIPT_DIR}/data/jf_mc}"
  JF_DATA_DIR="${JF_DATA_DIR:-${SCRIPT_DIR}/data/jf_data}"
fi
# Stop here instead of letting docker mount an empty directory; docker -v needs
# absolute paths
for d in "${JF_MC_DIR}" "${JF_DATA_DIR}"; do
  [ -d "${d}" ] || { echo "Missing fit inputs: ${d} (see header)"; exit 1; }
done
JF_MC_DIR="$(cd "${JF_MC_DIR}" && pwd)"
JF_DATA_DIR="$(cd "${JF_DATA_DIR}" && pwd)"
echo "Fit inputs: MC ${JF_MC_DIR}, data ${JF_DATA_DIR}"

# NUDOCK_SCHEMAS_DIR, if set, is a *host* directory of NuDock schemas (e.g. a
# nudock-schemas checkout) that the server uses instead of the ones baked into
# the image, to try out schema changes without rebuilding, e.g.:
#   NUDOCK_SCHEMAS_DIR=../nudock-schemas/schemas ./run_container_docker.sh
SCHEMAS_ARGS=()
if [ -n "${NUDOCK_SCHEMAS_DIR}" ]; then
  SCHEMAS_HOST_DIR="$(cd "${NUDOCK_SCHEMAS_DIR}" && pwd)" || exit 1
  SCHEMAS_ARGS=(-v "${SCHEMAS_HOST_DIR}:/nudock-schemas:ro" -e NUDOCK_SCHEMAS_DIR=/nudock-schemas)
fi

# NUDOCK_COMM (localhost|unix), NUDOCK_PORT and NUDOCK_VERBOSITY
# (error|warning|info|debug) are forwarded from the host environment if set,
# e.g.:  NUDOCK_COMM=unix NUDOCK_VERBOSITY=warning ./run_container_docker.sh
docker run --rm -it \
  --platform "${DOCKER_PLATFORM}" \
  --name nova_server \
  -e NUDOCK_COMM \
  -e NUDOCK_PORT \
  -e NUDOCK_VERBOSITY \
  "${SCHEMAS_ARGS[@]}" \
  -v "${JF_MC_DIR}:/jf_mc" \
  -v "${JF_DATA_DIR}:/jf_data" \
  novat2k_test
