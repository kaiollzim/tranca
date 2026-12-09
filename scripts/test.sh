#!/bin/zsh
# Roda os testes do núcleo sem SwiftPM (o SwiftPM do Command Line Tools não linka o manifesto nesta máquina).
set -euo pipefail
cd "${0:A:h}/.."
CLT=/Library/Developer/CommandLineTools
FW=$CLT/Library/Developer/Frameworks
mkdir -p build
swiftc -target arm64-apple-macosx14.0 -module-name TrancaTests -parse-as-library \
  -F $FW -Xlinker -rpath -Xlinker $FW -plugin-path $CLT/usr/lib/swift/host/plugins/testing \
  Sources/TrancaCore/*.swift Tests/TrancaCoreTests/*.swift Tests/run.swift -o build/tests
DYLD_LIBRARY_PATH=$CLT/Library/Developer/usr/lib ./build/tests
