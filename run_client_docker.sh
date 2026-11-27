#!/bin/bash
# Mac-friendly replacement for run_client.sh (which requires Singularity).
# Runs the test client inside the already-running nova_server container.
# Start the server first with: ./run_container_docker.sh

# Forward NUDOCK_COMM/NUDOCK_PORT so the client matches the server's settings,
# and NUDOCK_VERBOSITY (error|warning|info|debug) for the client's own log level
docker exec -it -e NUDOCK_COMM -e NUDOCK_PORT -e NUDOCK_VERBOSITY nova_server /nova/run_client.sh
