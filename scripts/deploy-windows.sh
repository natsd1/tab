#!/usr/bin/env bash
# Windows helper: run deploy.sh from Git Bash with the Gno tools on PATH,
# and keep the window open so you can read the result. Output (never your
# password, which gnokey doesn't echo) is also saved to deploy.log.
#
#   "C:\Program Files\Git\bin\bash.exe" scripts/deploy-windows.sh [key]
cd "$(dirname "$0")/.."
export PATH="$HOME/go/bin:$PATH"
KEY=${1:-mykey}
{
	echo "== $(date) =="
	echo "keys:"; gnokey list
} >deploy.log 2>&1

if ! gnokey list | grep -qE "^[0-9]+\. $KEY "; then
	echo "There's no key called '$KEY' on this PC yet."
	echo "Recover it now: type a password twice, then your 24 words."
	echo "Nothing you type here is shown or saved to the log."
	echo
	gnokey add "$KEY" -recover
	echo "keys after recover:" >>deploy.log
	gnokey list >>deploy.log 2>&1
	echo
fi

REALM="${2:-${REALM:-tab}}" bash scripts/deploy.sh "$KEY" 2>&1 | tee -a deploy.log
echo "exit: ${PIPESTATUS[0]}" | tee -a deploy.log
echo
read -rp "Press Enter to close this window"
