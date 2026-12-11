#!/usr/bin/env bash
# CI only: test with a known password without changing the user's default hash.
set -Eeuo pipefail
[[ ${CI:-} == true ]] || { echo 'CI-only script'; exit 1; }
source scripts/bundle.env
test_hash=$(docker run --rm --pull never --network none --entrypoint node "$WG_LOCAL_IMAGE" -e 'console.log(require("bcryptjs").hashSync("ci-test-password-only",12))')
printf "\nPASSWORD_HASH='%s'\n" "$test_hash" >> .env
