#!/usr/bin/env bash
# Deploys p/settle and r/tab under your own address namespace.
#
#   ./scripts/deploy.sh <gnokey key name>
#
# The repo uses "barkeep" as a placeholder namespace so it runs in gnodev as-is.
# On a real network only your address can publish under gno.land/{p,r}/<addr>/,
# so this copies both packages to a temp dir, swaps the namespace, and runs
# addpkg for each (settle first, since tab imports it).
#
# Defaults to the current testnet (Onyx). Override with CHAINID and REMOTE,
# e.g. CHAINID=dev REMOTE=127.0.0.1:26657 for a local gnodev.
set -euo pipefail

KEY=${1:?usage: deploy.sh <key name>}
CHAINID=${CHAINID:-onyx-1}
REMOTE=${REMOTE:-https://rpc.onyx.testnets.gno.land:443}

ADDR=$(gnokey list ${KEYHOME:+-home "$KEYHOME"} | grep -E "^[0-9]+\. $KEY " | sed -E 's/.*addr: ([a-z0-9]+).*/\1/')
if [[ -z "$ADDR" ]]; then
	echo "no key called '$KEY' (see: gnokey list)" >&2
	exit 1
fi

ROOT=$(cd "$(dirname "$0")/.." && pwd)
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

cp -r "$ROOT/gno/p/barkeep/settle" "$WORK/settle"
cp -r "$ROOT/gno/r/barkeep/tab" "$WORK/tab"
find "$WORK" -type f \( -name '*.gno' -o -name 'gnomod.toml' \) -exec sed -i "s#/barkeep/#/$ADDR/#g" {} +

deploy() { # deploy <dir> <pkgpath>
	echo "Deploying $2"
	local args=(
		-pkgdir "$1" -pkgpath "$2"
		-gas-fee 1000000ugnot -gas-wanted 150000000 -max-deposit 20000000ugnot
		-broadcast -chainid "$CHAINID" -remote "$REMOTE"
	)
	[[ -n "${KEYHOME:-}" ]] && args+=(-home "$KEYHOME")
	if [[ -n "${DEV_EMPTY_PASSWORD:-}" ]]; then
		# Local dev keys only: they have an empty password.
		echo "" | gnokey maketx addpkg "${args[@]}" -insecure-password-stdin "$KEY"
	else
		gnokey maketx addpkg "${args[@]}" "$KEY" # asks for your password
	fi
}

wait_live() { # the next tx needs the new sequence number, and tab needs settle
	for _ in $(seq 1 30); do
		gnokey query vm/qfile -data "$1" -remote "$REMOTE" >/dev/null 2>&1 && return 0
		sleep 2
	done
	echo "$1 is not live after a minute; check https://gpas.latest.testnets.gno.land" >&2
	exit 1
}

deploy "$WORK/settle" "gno.land/p/$ADDR/settle"
wait_live "gno.land/p/$ADDR/settle"
deploy "$WORK/tab" "gno.land/r/$ADDR/tab"

case "$CHAINID" in
onyx-1) WEB=https://onyx.testnets.gno.land ;;
dev) WEB=http://127.0.0.1:8888 ;;
*) WEB="(your gnoweb)" ;;
esac
echo
echo "Done: $WEB/r/$ADDR/tab"
