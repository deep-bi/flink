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

# Builds the Flink binary distribution the way make_binary_release in
# tools/releasing/create_binary_release.sh does, without GPG signing and without the PyFlink release,
# which needs wheels built elsewhere.
#
# Usage: build-binary-release.sh <version>
#   Run it from the repository root with JDK 8 (the release profile enforces it).
#   Writes tools/releasing/release/flink-<version>-bin-scala_2.12.tgz and its .sha512.

set -euo pipefail

VERSION="${1:-${VERSION:-}}"
if [[ -z "${VERSION}" ]]; then
  echo "::error::VERSION is not set (pass as arg1 or env VERSION)"
  exit 1
fi

FLINK_DIR="$(pwd)"
MVN="${MVN:-${FLINK_DIR}/mvnw}"
# the scala version stays in the name to keep the upstream naming scheme
NAME="flink-${VERSION}-bin-scala_2.12"
RELEASE_DIR="${FLINK_DIR}/tools/releasing/release"
DIST_DIR="${FLINK_DIR}/flink-dist/target/flink-${VERSION}-bin"

"${MVN}" -B clean package -Prelease -pl flink-dist -am -Dgpg.skip -Dcheckstyle.skip=true -DskipTests

if [[ ! -d "${DIST_DIR}/flink-${VERSION}" ]]; then
  echo "::error::Missing distribution directory ${DIST_DIR}/flink-${VERSION}"
  exit 1
fi

mkdir -p "${RELEASE_DIR}"
(
  cd "${DIST_DIR}"
  "${FLINK_DIR}/tools/releasing/collect_license_files.sh" "./flink-${VERSION}" "./flink-${VERSION}"
  tar czf "${RELEASE_DIR}/${NAME}.tgz" "flink-${VERSION}"
)
(
  cd "${RELEASE_DIR}"
  sha512sum "${NAME}.tgz" > "${NAME}.tgz.sha512"
)

ls -lh "${RELEASE_DIR}"
