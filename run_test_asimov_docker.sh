#!/bin/bash
# Runs test_asimov.C (exercises the /set_asimov_point endpoint) inside the
# already-running nova_server container.
# Start the server first with: ./run_container_docker.sh

docker exec -it -e JOINTFIT_DIR=/nova/jointfit_novat2k nova_server bash -c \
  'cd $(mktemp -d) && root -l -b -q $JOINTFIT_DIR/CAFAna/load_libs.C $JOINTFIT_DIR/CAFAna/test_asimov.C++'
