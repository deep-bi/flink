#!/usr/bin/env bash

# Copyright 2026 Deep BI, Inc.
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.
#--------------------------------------------------------------------

# Smoke-tests the binary distribution that build-binary-release.sh wrote: checks the sha512, unpacks it,
# starts a local cluster, runs the bundled streaming and batch WordCount examples and checks that both
# jobs finished.
#
# Usage: test-dist.sh <version>
#   Run it from the repository root. Unpacks into dist-test/.

set -euo pipefail

VERSION="${1:-${VERSION:-}}"
if [[ -z "${VERSION}" ]]; then
  echo "::error::VERSION is not set (pass as arg1 or env VERSION)"
  exit 1
fi

RELEASE_DIR="${RELEASE_DIR:-tools/releasing/release}"
NAME="flink-${VERSION}-bin-scala_2.12"
TARBALL="${RELEASE_DIR}/${NAME}.tgz"
SHAFILE="${RELEASE_DIR}/${NAME}.tgz.sha512"
TEST_DIR="dist-test"
REST_URL="http://localhost:8081"

for f in "${TARBALL}" "${SHAFILE}"; do
  if [[ ! -f "${f}" ]]; then
    echo "::error::Missing ${f}"
    exit 1
  fi
done

echo "-------- Verify the sha512 and unpack the archive --------"
(cd "${RELEASE_DIR}" && sha512sum --check "${NAME}.tgz.sha512")

rm -rf "${TEST_DIR}"
mkdir -p "${TEST_DIR}"
tar -xzf "${TARBALL}" -C "${TEST_DIR}"
cd "${TEST_DIR}/flink-${VERSION}"

echo "-------- Start a local cluster --------"
trap './bin/stop-cluster.sh || true' EXIT
./bin/start-cluster.sh

for _ in $(seq 1 60); do
  if curl -fsS "${REST_URL}/taskmanagers" | grep -q '"slotsNumber"'; then
    break
  fi
  sleep 2
done
if ! curl -fsS "${REST_URL}/taskmanagers" | grep -q '"slotsNumber"'; then
  echo "::error::No TaskManager registered with the JobManager after 120 seconds"
  exit 1
fi
echo "Cluster is up"

echo "-------- Run the WordCount examples --------"
# bin/flink run is attached by default, so it fails when the job fails
./bin/flink run examples/streaming/WordCount.jar
./bin/flink run examples/batch/WordCount.jar

overview="$(curl -fsS "${REST_URL}/jobs/overview")"
echo "${overview}"
finished="$(jq '[.jobs[] | select(.state == "FINISHED")] | length' <<< "${overview}")"
if (( finished != 2 )); then
  echo "::error::Expected 2 finished jobs, found ${finished}"
  exit 1
fi

echo "Distribution ${VERSION} passed the smoke test"
