# Tab

A shared bar tab on gno.land. Friends log what they paid for, the realm keeps
everyone's balance, and when it's time to square up it tells you the fewest
payments that clear the whole table. If the tab is in GNOT, you can pay right
from the page and the coins go straight to whoever is owed.

![Settle-up diagram for a six-person tab](docs/climbing.svg)

*That diagram is the realm's own `Render` output: an SVG drawn on chain,
shown inline by gnoweb. No frontend, no indexer.*

- **Live on testnet (Onyx):** <https://onyx.testnets.gno.land/r/g1kc0qceav30jht5d3ue7nmadxehlw7jvvrtprf0/tab/v2>
  (v1, without the dashboard, stays at [`.../tab`](https://onyx.testnets.gno.land/r/g1kc0qceav30jht5d3ue7nmadxehlw7jvvrtprf0/tab))
- **Settle package:** <https://onyx.testnets.gno.land/p/g1kc0qceav30jht5d3ue7nmadxehlw7jvvrtprf0/settle>
- **Demo video:** *(link)*

## Why

Every group trip ends the same way: one person paid for the flat, someone else
got dinner, three people covered taxis, and now there's a spreadsheet. Apps like
Splitwise fix the maths but not the last step, which is actually moving the
money, and they own your data.

On gno.land the ledger is public and the settle-up can be a real payment.
Gno makes the rest cheap: the realm renders its own UI as Markdown, gnoweb
turns `<gno-form>` into wallet-ready transactions, and the whole app is seven
small Gno files you can read in one sitting.

## What you can do

| | |
|---|---|
| **Open a tab** | In GNOT, or any 3-letter currency (USD, EUR, NGN, JPY…). Add friends by address and give yourself a nickname. |
| **Log a bill** | `42.50`, split between everyone, or `ana:2, ben` for uneven shares. Splits are exact to the smallest unit: 10.00 three ways is 3.34 / 3.33 / 3.33, never 3.33 × 3 with a cent lost. |
| **See who owes what** | Per-person balances, the settle-up diagram, and a ledger with every line ever logged. |
| **Your dashboard** | Paste your address and get one page for all your tabs: what you owe and are owed per currency, your next steps (with *pay now* and *confirm* links ready), and your recent activity. |
| **Watch it happen** | The home page shows the latest bills and payments across every tab. |
| **Settle up in GNOT** | Each suggested payment has a *pay now* link that opens the call page with the amount pre-filled. The realm forwards the coins in the same transaction. |
| **Settle up off chain** | For a EUR tab, pay however you like. The person who *received* the money confirms it with `GotPaid`. |
| **Fix mistakes** | Void a bill you logged, or a payment you confirmed. Voided lines stay visible, struck through. |

## The rules that keep it honest

A shared ledger only works if nobody can quietly make their own debt disappear.

1. **You can only log bills you paid.** `AddExpense` always books the caller as the payer.
2. **Only the receiver can confirm an off-chain payment.** If Ben could mark his own debt as paid, the tab would be meaningless.
3. **Payments can't overshoot.** You can only pay someone who is owed, and only up to the smaller of what you owe and what they're owed. No accidental credits, no money parked in the realm.
4. **GNOT never sits in the realm.** `Pay` forwards the attached coins to the recipient in the same call. The realm's balance stays at zero.
5. **`Pay` only accepts direct wallet calls.** `OriginSend()` only proves the coins arrived if nothing ran between the wallet and the realm. A `maketx run` script or a middleman realm could spend them first, so `Pay` requires `IsUserCall()` (see *Verifying inbound Coin payments* in the Gno docs). There's a test that tries it through a fake realm.
6. **On-chain payments are final.** They can't be voided; the coins already moved.
7. **Everything a user types is escaped** before it reaches Markdown, and nicknames are restricted to `a-z 0-9 - _`, so a memo like `[click me](https://evil)` renders as plain text.

## How settling works

The maths lives in its own package, [`p/settle`](gno/p/barkeep/settle), so any
realm can use it: trips, DAOs paying contributors, guilds splitting server bills.

```go
plan, err := settle.Plan(map[string]int64{"ana": 30, "ben": -10, "cleo": -20})
// cleo -> ana 20, ben -> ana 10
```

Finding the true minimum number of payments is NP-hard (it's a subset-sum
problem in disguise), so `Plan` does what people do at the table:

1. Pair up anyone who owes **exactly** what someone else is owed. One payment clears two people.
2. Then have the biggest debtor pay the biggest creditor, and repeat.

The result never has more than *n − 1* payments, and it's deterministic: same
balances, same plan, whatever order the map iterates in. Pass 1 is what the
greedy approach usually misses. In the test case `c1 +60, c2 +40, d1 −40, d2 −35, d3 −25`,
pure greedy needs four payments and `Plan` needs three.

`settle` also has `Split(total, weights)` (largest-remainder rounding, always
sums to the total) and `ParseAmount`/`FormatAmount` for decimal strings.

## Building on Tab

Other realms can read balances directly:

```go
import "gno.land/r/<addr>/tab"

owed := tab.Balance(tabID, someAddress) // >0: is owed, <0: owes
```

Every action emits an event (`TabOpened`, `Expense`, `Payment`, `Voided`, `MemberAdded`)
with the tab number, so indexers and bots can follow along.

## Run it locally

You need [Go](https://go.dev/dl/) and the Gno tools (`gno`, `gnodev`, `gnokey`).
From a clone of [gnolang/gno](https://github.com/gnolang/gno), run `make install`.

```sh
cd gno
gno test ./...                                    # 17 tests
gnodev -paths gno.land/r/barkeep/tab,gno.land/p/barkeep/settle
```

Then open <http://127.0.0.1:8888/r/barkeep/tab>.

`scripts/seed-local.sh` fills a local chain with three example tabs (a GNOT
trip, a EUR flat-share and a six-person climbing night) so there's something to
look at. Read the header comment for the keys it expects.

`barkeep` is a placeholder namespace so the code runs in gnodev without edits.

## Deploy

On a real network you publish under your own address, so `scripts/deploy.sh`
copies both packages, swaps `barkeep` for your address and runs `addpkg` for
each, settle first:

```sh
./scripts/deploy.sh mykey     # mykey = a key in `gnokey list`, funded from the faucet
```

On Windows, run `scripts/deploy-windows.sh` with Git Bash in a normal console
window: it puts the Gno tools on PATH, offers to recover your key if gnokey
doesn't have it yet, and keeps the window open at the end.

Published packages can't be replaced, so a new version of the realm goes to a
new path: `REALM=tab/v2 ./scripts/deploy.sh mykey`. The script skips `settle`
if it's already on chain.

It targets the Onyx testnet (`onyx-1`) by default. A deploy locks roughly
7 GNOT of storage deposit, so get at least 10 from <https://faucet.gno.land>.

## Layout

```
gno/p/barkeep/settle/   settle-up maths: Plan, Split, amounts (pure package)
gno/r/barkeep/tab/
  tab.gno               state, balances, split parsing, payment checks
  public.gno            the transactions: OpenTab, AddExpense, Pay, GotPaid, Void, ...
  render.gno            gnoweb pages: home, tab, ledger pages
  dashboard.gno         your-tabs dashboard and activity feeds
  svg.gno               the table diagram
  tab_test.gno          flows, payment guards, render escaping
scripts/                local seed data, deploy
```

## Limits and what's next

- A tab holds up to 24 people. The diagram shows up to 12 and, past that, only the people with money still moving.
- Off-chain tabs trust the receiver to confirm payments, which is the right default, but there's no dispute flow yet.
- Next up: GRC20 settlement (pay a USD tab in a stablecoin), recurring bills for flat-shares, and closing a tab once everyone's square.

## License

MIT
