#!/bin/bash
# Builds and runs every test target. Each Swift test file has its own @main entry point,
# so it is compiled together with all app sources except the app entry point.
set -uo pipefail
cd "$(dirname "$0")/.."

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

sources=()
while IFS= read -r file; do sources+=("$file"); done < <(find Sources -name '*.swift' ! -name 'CineCaptionApp.swift' | sort)

failed=0
for test in Tests/*Tests.swift; do
  name="$(basename "$test" .swift)"
  [ "$name" = "ComparisonPerformanceTests" ] && continue
  if ! swiftc -module-cache-path "$work/cache" "${sources[@]}" "$test" -o "$work/$name" \
      -framework SwiftUI -framework AppKit -framework Security > "$work/$name.build.log" 2>&1; then
    echo "FAIL (build) $name"; grep -m5 'error:' "$work/$name.build.log"; failed=1; continue
  fi
  if (cd "$work" && "./$name" > "$work/$name.log" 2>&1); then
    echo "PASS $name"
  else
    echo "FAIL $name"; tail -5 "$work/$name.log"; failed=1
  fi
done

if python3 Tests/TranscriptionPolicyTests.py > "$work/transcription.log" 2>&1; then
  echo "PASS TranscriptionPolicyTests"
else
  echo "FAIL TranscriptionPolicyTests"; tail -5 "$work/transcription.log"; failed=1
fi

if python3 Tests/run_comparison_performance.py > "$work/comparison.log" 2>&1; then
  echo "PASS ComparisonPerformanceTests"
else
  echo "FAIL ComparisonPerformanceTests"; tail -5 "$work/comparison.log"; failed=1
fi

exit $failed
