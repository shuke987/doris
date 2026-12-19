#!/usr/bin/env bash
# Licensed to the Apache Software Foundation (ASF) under one
# or more contributor license agreements.  See the NOTICE file
# distributed with this work for additional information
# regarding copyright ownership.  The ASF licenses this file
# to you under the Apache License, Version 2.0 (the
# "License"); you may not use this file except in compliance
# with the License.  You may obtain a copy of the License at
#
#   http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing,
# software distributed under the License is distributed on an
# "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY
# KIND, either express or implied.  See the License for the
# specific language governing permissions and limitations
# under the License.

# Exercise the FE Maven invocation without downloading dependencies.
set -eo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "${tmp}"' EXIT
sed -n '/^function build_fe_modules() {$/,/^}$/p' "${root}/build.sh" >"${tmp}/build-fe.sh"
# shellcheck source=/dev/null
source "${tmp}/build-fe.sh"

MVN_CMD=mock_maven
FE_MODULES=fe-core
BUILD_OBS_DEPENDENCIES=1
BUILD_COS_DEPENDENCIES=1
FE_MAVEN_THREADS=4
FE_MAVEN_RETRY_THREADS=1
MAVEN_OPTS=-Xmx2g
unset MVN_OPT USER_SETTINGS_MVN_REPO DISABLE_JAVA_CHECK_STYLE

mock_maven() {
    echo "${!#} ${MAVEN_OPTS}" >>"${tmp}/calls"
    if [[ "${!#}" == 4 && -n "${failure:-}" ]]; then
        echo "${failure}"
        return 1
    fi
}

failure='Could not acquire lock(s)'
build_fe_modules
[[ "${MAVEN_OPTS}" == -Xmx2g ]]
failure=
MAVEN_OPTS='-Xmx2g -Daether.syncContext.named.time=42' build_fe_modules
MAVEN_OPTS='-Daether.syncContext.named.time.unit=MINUTES' build_fe_modules
FE_MAVEN_THREADS=1 build_fe_modules
failure='Compilation failure'
if build_fe_modules; then
    echo 'A compilation error should fail the build' >&2
    exit 1
fi
diff -u - "${tmp}/calls" <<'EXPECTED'
4 -Daether.syncContext.named.time=300 -Xmx2g
1 -Xmx2g
4 -Xmx2g -Daether.syncContext.named.time=42
4 -Daether.syncContext.named.time.unit=MINUTES
1 -Xmx2g
4 -Daether.syncContext.named.time=300 -Xmx2g
EXPECTED
