#!/bin/sh
# Run every tests/test_*.sh; exit non-zero if any fails.
dir=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd -P)
status=0
for t in "$dir"/test_*.sh; do
  ${TEST_SHELL:-sh} "$t" || status=1
done
if [ "$status" -eq 0 ]; then echo 'all tests passed'; else echo 'some tests failed'; fi
exit "$status"
