#!/bin/bash
# Runs test_spectra.C (exercises the /get_data_spectrum and /get_mc_spectrum
# endpoints) inside the already-running nova_server container.
# Start the server first with: ./run_container_docker.sh

docker exec -it -e JOINTFIT_DIR=/nova/jointfit_novat2k nova_server bash -c \
  'cd $(mktemp -d) && root -l -b -q $JOINTFIT_DIR/CAFAna/load_libs.C $JOINTFIT_DIR/CAFAna/test_spectra.C++'
