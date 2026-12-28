#!/bin/zsh
# Runs the checks in Tests/. Needs only Apple's Command Line Tools.
set -e
cd "${0:A:h}/.."
tmp=$(mktemp -d)
swiftc -swift-version 5 Tests/main.swift Sources/Polished/{Engine,Style,TextAccess,WordDiff}.swift -o "$tmp/tests"
"$tmp/tests"
