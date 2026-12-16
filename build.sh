#!/bin/bash
# Build Stratos Chrono with the Garmin Connect IQ SDK.
#   bash build.sh <device>   one device build into build/
#   bash build.sh export     signed store package build/StratosChrono.iq
#   bash build.sh test       unit-test build for fenix6pro (run: monkeydo build/StratosChrono-tests.prg fenix6pro -t)
# The live store listing is signed with ~/garmin-upload-tool/build-test/test_key.der; updates must use the same key.
set -euo pipefail
cd "$(dirname "$0")"
SDK="${CIQ_SDK:-$(cat "$HOME/Library/Application Support/Garmin/ConnectIQ/current-sdk.cfg")}"
if [ -x '/Applications/Android Studio.app/Contents/jbr/Contents/Home/bin/java' ]; then
    export PATH="/Applications/Android Studio.app/Contents/jbr/Contents/Home/bin:$PATH"
fi
KEY="${CIQ_SIGNING_KEY:-$HOME/garmin-upload-tool/build-test/test_key.der}"
mkdir -p build
MC=(java -Xms256m -Djava.awt.headless=true -Dfile.encoding=UTF-8 -classpath "$SDK/bin/monkeybrains.jar" com.garmin.monkeybrains.Monkeybrains)
case "${1:-fenix6pro}" in
  export) "${MC[@]}" -f monkey.jungle -e -o build/StratosChrono.iq -y "$KEY" -r -w ;;
  test) "${MC[@]}" -f monkey.jungle -d fenix6pro -o build/StratosChrono-tests.prg -y "$KEY" -t -w ;;
  *) "${MC[@]}" -f monkey.jungle -d "$1" -o "build/StratosChrono-$1.prg" -y "$KEY" -w ;;
esac
