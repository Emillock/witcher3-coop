#!/usr/bin/env bash
# Deploys the Witcher Online scripts + client (with the compat stand-ins) and the test bot, then runs a
# compile-only check.
# Usage: compile.sh <tag> [extra deploy args...]
set -u
T=$(cd "$(dirname "$0")" && pwd)
tag=$1; shift
cd "$T"
cfg() { python -c "import config; print(config.$1)"; }
TW=$(cygpath -w "$T"); WO=$(cfg WO); WORK=$(cfg WORK)
mkdir -p "$(cygpath -u "$WORK")/compile"
rm -f "$(cygpath -u "$WORK")/compile/$tag.txt"  # a report left by an earlier run with this tag
# the scene input table (scene_inputs.py), when it has been built: without it no member can follow a cutscene
table=""
if [ -f "$(cygpath -u "$WORK")/scene_inputs.txt" ]; then
  table="$WORK\\scene_inputs.txt=mods\\modWitcherOnline\\scene_inputs.txt"
fi
if ! deploy_out=$(python -I deploy.py install --scripts-only --dlc --no-gwent \
  ${table:+--extra "$table"} \
  --extra "$WO\\client\\build\\Release\\WitcherOnlineClient.asi=bin\\x64_dx12\\WitcherOnlineClient.asi" \
  --extra "$TW\\w3test\\modW3Test=mods\\modW3Test" \
  --extra "$TW\\w3test\\build\\w3test.asi=bin\\x64_dx12\\w3test.asi" \
  "$@" 2>&1); then
  echo "DEPLOY FAILED - nothing was compiled:"
  echo "$deploy_out" | tail -6
  exit 1
fi
echo "$deploy_out" | tail -1
run_out=$(WO_USERNAME=CompileBot WO_SERVER_IP=127.0.0.1 WO_SERVER_PORT=41999 python w3run.py --timeout 240 --tag "$tag" --errors "$WORK\\compile\\$tag.txt" --show 0 --sandbox "$WORK\\sandbox-compile" -- -verifyscriptsandexit 2>&1)
echo "$run_out" | grep -E "ERRORS|exited|killed"
f="$(cygpath -u "$WORK")/compile/$tag.txt"
# The game can compile the mods, decide not to load them and carry on: it writes Enabled=false for each and
# exits as if all were well, which used to read here as a pass and left every later run bot-less and silent.
refused=$(python -c "import sandbox, sys; print(','.join(sandbox.mods_refused(sys.argv[1])))" "$WORK\sandbox-compile")
if [ -n "$refused" ]; then
  echo "MODS REFUSED ($refused): the game would not load them and ran on without them - not a pass"
  [ -f "$f" ] && grep "^Error" "$f" | sed -E 's/\(([0-9]+)\)/:\1/' | head -${SHOW:-60}
  exit 1
fi
if [ -f "$f" ]; then
  errors=$(grep -c '^Error' "$f")
  echo "errors: $errors  warnings: $(grep -c '^Warning' "$f")"
  grep "^Error" "$f" | sed -E 's/\(([0-9]+)\)/:\1/' | head -${SHOW:-60}
  [ "$errors" -eq 0 ] || exit 1
elif echo "$run_out" | grep -q "exited rc="; then
  echo "no compile errors"
else
  # no report and no exit line: the game never got as far as verifying, so this is not a pass
  echo "COMPILE CHECK DID NOT RUN - no report at $f, and the game did not exit:"
  echo "$run_out" | tail -6
  exit 1
fi
