#!/bin/bash

# Entrypoint of the build images. Before the actual command is run, the vcpkg checkout is
# updated to the newest commit, so that the images do not have to be rebuilt whenever
# the vcpkg baseline is moved. If the update fails, the existing checkout is used
git -C /vcpkg pull -q && /vcpkg/bootstrap-vcpkg.sh -disableMetrics

exec "$@"
