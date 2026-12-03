#!/usr/bin/env bash
# Windows helper: run deploy.sh from Git Bash with the Gno tools on PATH,
# and keep the window open so you can read the result. Output (never your
# password, which gnokey doesn't echo) is also saved to deploy.log.
#
#   "C:\Program Files\Git\bin\bash.exe" scripts/deploy-windows.sh [key] [realm]
#   "C:\Program Files\Git\bin\bash.exe" scripts/deploy-windows.sh mykey tab/v3
#
# Keys live in .gnokeys/ next to the project (git-ignored) rather than gnokey's
# shared default store, which kept losing them on this setup. Set KEYHOME to
# use another key store.
cd "$(dirname "$0")/.."
export PATH="$HOME/go/bin:$PATH"
export KEYHOME=${KEYHOME:-$PWD/.gnokeys}
KEY=${1:-mykey}
{
	echo "== $(date) =="
	echo "keys:"; gnokey list -home "$KEYHOME"
} >deploy.log 2>&1

if ! gnokey list -home "$KEYHOME" | grep -qE "^[0-9]+\. $KEY "; then
	echo "There's no key called '$KEY' in $KEYHOME yet."
	echo "Recover it now: your 24 words first (they DO show on screen),"
	echo "then a password twice (that one doesn't). Neither goes into the log."
	echo
	gnokey add "$KEY" -recover -home "$KEYHOME"
	echo "keys after recover:" >>deploy.log
	gnokey list -home "$KEYHOME" >>deploy.log 2>&1
	echo
fi

REALM="${2:-${REALM:-tab}}" bash scripts/deploy.sh "$KEY" 2>&1 | tee -a deploy.log
echo "exit: ${PIPESTATUS[0]}" | tee -a deploy.log
echo
read -rp "Press Enter to close this window"
