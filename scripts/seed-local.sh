#!/usr/bin/env bash
# Fills a local gnodev chain with a believable tab, for demos and screenshots.
#
#   KEYHOME=path/to/keybase ./scripts/seed-local.sh
#
# Expects keys named ana, ben and cleo (empty password) in $KEYHOME, all three
# funded in gnodev with -add-account. Never point this at a real network.
set -euo pipefail

KEYHOME=${KEYHOME:?set KEYHOME to the dev keybase}
REMOTE=${REMOTE:-127.0.0.1:26657}
PKG=${PKG:-gno.land/r/barkeep/tab}

addr() { gnokey list -home "$KEYHOME" | grep " $1 " | sed -E 's/.*addr: ([a-z0-9]+).*/\1/'; }
ANA=$(addr ana); BEN=$(addr ben); CLEO=$(addr cleo)

call() { # call <key> <func> [send] -- args...
	local key=$1 fn=$2 send=$3; shift 4
	local args=()
	for a in "$@"; do args+=(-args "$a"); done
	echo "" | gnokey maketx call -pkgpath "$PKG" -func "$fn" "${args[@]}" \
		${send:+-send "$send"} -gas-fee 1000000ugnot -gas-wanted 50000000 \
		-broadcast -chainid dev -remote "$REMOTE" \
		-home "$KEYHOME" -insecure-password-stdin "$key" >/dev/null
	echo "  $key: $fn $*"
}

echo "Opening tab..."
call ana OpenTab "" -- "Lisbon, March" "GNOT" "$BEN, $CLEO" "ana"
call ben SetNickname "" -- 1 "ben"
call cleo SetNickname "" -- 1 "cleo"

echo "Logging bills..."
call ana  AddExpense "" -- 1 "Airbnb, 3 nights" "312" ""
call ben  AddExpense "" -- 1 "Pastéis de nata (too many)" "14.4" ""
call cleo AddExpense "" -- 1 "Tram 28 tickets" "9" "ana, ben"
call ben  AddExpense "" -- 1 "Fado dinner" "96" "ana:2, ben, cleo"
call ana  AddExpense "" -- 1 "Ginjinha round" "6" ""

echo "Cleo pays part of her share in GNOT..."
call cleo Pay "40000000ugnot" -- 1 "$ANA"

echo "A second, euro-denominated tab..."
call ben OpenTab "" -- "Flat 4B bills" "EUR" "$ANA" "ben"
call ana SetNickname "" -- 2 "ana"
call ben AddExpense "" -- 2 "Electricity, Feb" "84.20" ""
call ana AddExpense "" -- 2 "Internet" "35" ""
call ben GotPaid "" -- 2 "ana" "10" "Bizum"

echo "A bigger table: six climbers, three of whom never pay..."
DAN=g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5   # gnodev's default dev account
EVE=g1us8428u2a5satrlxzagqqa5m6vmuze025anjlj   # well-known local test1 address
FIN=g1manfred47kzduec920z88wfr64ylksmdcedlf5
call cleo OpenTab "" -- "Thursday climbing" "USD" "$ANA $BEN" "cleo"
call cleo AddMember "" -- 3 "$DAN" "dan"
call cleo AddMember "" -- 3 "$EVE" "eve"
call cleo AddMember "" -- 3 "$FIN" "fin"
call ana  SetNickname "" -- 3 "ana"
call ben  SetNickname "" -- 3 "ben"
call cleo AddExpense "" -- 3 "Day passes x6" "126" ""
call ana  AddExpense "" -- 3 "Shoe rental" "24" "ana, dan, eve, fin"
call ben  AddExpense "" -- 3 "Burritos after" "71.40" ""

echo "Done. Open http://127.0.0.1:8888/r/barkeep/tab:1"
