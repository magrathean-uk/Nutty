#!/bin/bash
# thrift.sh : the checks of Sources/Thrift.swift, Tests/ThriftChecks.swift. It takes the three policies out of
# Presentation.swift and leaves the rest of the game out, so it is built in a few seconds.
set -euo pipefail
cd "$(dirname "$0")/.."
p=$(mktemp -d "${TMPDIR:-/tmp}/thrift.XXXXXX"); trap 'rm -rf "$p"' EXIT
{ echo 'import Foundation'; for name in SamplePolicy RayPolicy LensPolicy; do sed -n "/^struct $name /,/^}/p" Sources/Presentation.swift; done
  echo "enum ContactTracer {static let most = $(grep -c '' <(grep 'static let steps: \[(sky' Sources/Tracing.swift | grep -oE '\([0-9]+,[0-9]+\)'))-1}"; } >"$p/policies.swift"
xcrun swiftc -O -swift-version 6 -parse-as-library "$p/policies.swift" Sources/Thrift.swift Tests/ThriftChecks.swift -o "$p/thrift"
"$p/thrift"
