#!/usr/bin/env bash
# Deploys p/settle and r/tab under your own address namespace.
#
#   ./scripts/deploy.sh <gnokey key name>
#   REALM=tab/v2 ./scripts/deploy.sh <key>   # publish a new version of the realm
#
# The repo uses "barkeep" as a placeholder namespace so it runs in gnodev as-is.
# On a real network only your address can publish under gno.land/{p,r}/<addr>/,
# so this copies both packages to a temp dir, swaps the namespace, and runs
# addpkg for each (settle first, since tab imports it).
#
# Published packages can't be replaced, so a new version of the realm needs a
# new path (REALM=tab/v2). settle is skipped if it's already on chain.
#
# Defaults to the current testnet (Onyx). Override with CHAINID and REMOTE,
# e.g. CHAINID=dev REMOTE=127.0.0.1:26657 for a local gnodev.
set -euo pipefail

KEY=${1:?usage: deploy.sh <key name>}
REALM=${REALM:-tab}
CHAINID=${CHAINID:-onyx-1}
REMOTE=${REMOTE:-https://rpc.onyx.testnets.gno.land:443}

ADDR=$(gnokey list ${KEYHOME:+-home "$KEYHOME"} | grep -E "^[0-9]+\. $KEY " | sed -E 's/.*addr: ([a-z0-9]+).*/\1/')
if [[ -z "$ADDR" ]]; then
	echo "no key called '$KEY' (see: gnokey list)" >&2
	exit 1
fi
SETTLE="gno.land/p/$ADDR/settle"
TAB="gno.land/r/$ADDR/$REALM"

ROOT=$(cd "$(dirname "$0")/.." && pwd)
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

cp -r "$ROOT/gno/p/barkeep/settle" "$WORK/settle"
cp -r "$ROOT/gno/r/barkeep/tab" "$WORK/tab"
find "$WORK" -type f \( -name '*.gno' -o -name 'gnomod.toml' \) -exec sed -i \
	-e "s#gno.land/r/barkeep/tab#$TAB#g" -e "s#/barkeep/#/$ADDR/#g" {} +

deploy() { # deploy <dir> <pkgpath>
	echo "Deploying $2"
	local args=(
		-pkgdir "$1" -pkgpath "$2"
		-gas-fee 1000000ugnot -gas-wanted 150000000 -max-deposit 20000000ugnot
		-broadcast -chainid "$CHAINID" -remote "$REMOTE"
	)
	[[ -n "${KEYHOME:-}" ]] && args+=(-home "$KEYHOME")
	# A tx sent right after another can be signed with a stale sequence number
	# and bounce; one retry a few seconds later fixes that.
	for attempt in 1 2; do
		if [[ -n "${DEV_EMPTY_PASSWORD:-}" ]]; then
			# Local dev keys only: they have an empty password.
			echo "" | gnokey maketx addpkg "${args[@]}" -insecure-password-stdin "$KEY" && return 0
		else
			gnokey maketx addpkg "${args[@]}" "$KEY" && return 0 # asks for your password
		fi
		is_live "$2" && return 0
		[[ $attempt == 1 ]] && echo "That didn't go through; trying once more in 6 seconds..." && sleep 6
	done
	return 1
}

is_live() {
	gnokey query vm/qfile -data "$1" -remote "$REMOTE" >/dev/null 2>&1
}

wait_live() { # the next tx needs the new sequence number, and tab needs settle
	for _ in $(seq 1 30); do
		is_live "$1" && return 0
		sleep 2
	done
	echo "$1 is not live after a minute; check https://gpas.latest.testnets.gno.land" >&2
	exit 1
}

if is_live "$TAB"; then
	echo "$TAB is already on chain and can't be replaced." >&2
	echo "Publish this version under a new path with REALM=..., e.g. tab/v2 or tab/v3" >&2
	exit 1
fi

if is_live "$SETTLE"; then
	echo "$SETTLE is already on chain, skipping it"
else
	deploy "$WORK/settle" "$SETTLE"
	wait_live "$SETTLE"
fi
deploy "$WORK/tab" "$TAB"

case "$CHAINID" in
onyx-1) WEB=https://onyx.testnets.gno.land ;;
dev) WEB=http://127.0.0.1:8888 ;;
*) WEB="(your gnoweb)" ;;
esac
echo
echo "Done: $WEB/r/$ADDR/$REALM"
