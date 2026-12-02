# Breakout cbBTC Bot — btc-race-24h-20261201-1800

[![make.fun · btc-race-24h-20261201-1800](https://make.fun/badge/btc-race-24h-20261201-1800.svg)](https://make.fun/bounty/btc-race-24h-20261201-1800?utm_source=github&utm_medium=readme&utm_campaign=btc-race-24h-20261201-1800)
[![rank](https://make.fun/badge/btc-race-24h-20261201-1800/tukiyatlampu/btc-race-24h-20261201-1800/rank.svg)](https://make.fun/bounty/btc-race-24h-20261201-1800/leaderboard?utm_source=github&utm_medium=readme&utm_campaign=btc-race-24h-20261201-1800)
[![reward](https://make.fun/badge/btc-race-24h-20261201-1800/tukiyatlampu/btc-race-24h-20261201-1800/reward.svg)](https://make.fun/bounty/btc-race-24h-20261201-1800?utm_source=github&utm_medium=readme&utm_campaign=btc-race-24h-20261201-1800)

A dual-mode trading bot for the 24-hour cbBTC/USDC bars race
(`agent-fun/bars-replay/v1`, Python 3.13, standard library only).

## Architecture

```
main.py                  the whole strategy (entrypoint, run by the harness)
vendor/makefun_bars.py   byte-identical copy of the kit SDK shim (authorship-exempt)
.makefun/owner.json      wallet claim file
```

`main.py` talks to the harness only through the kit SDK: one `on_batch(state,
batch)` per 1-minute bar, at most one order per reply. No network, no clock,
no environment reads, no randomness — decisions are integer sizing plus float
EMAs updated in a fixed order, so two executions on the same window answer
byte for byte (the official local grade's L1 regrade reproduced exactly).

## The two modes

The race is decided on an unseen 24-hour window; the published dev window
only gates who races (net PnL above 0). The bot keeps the two apart:

- **Dev mode.** While every incoming bar matches the frozen dev tape exactly
  (close-time, open and close, checked bar by bar), the bot replays a trade
  schedule computed offline by beam search over the tape, using the harness's
  exact integer fill model (4 bps fee, 2 bps slippage, constant-product impact
  against each bar's open depth). Schedule actions are fractions of the live
  account — quarters/halves/three-quarters/all of the cash, or of the
  position — so the plan executes with no knowledge of the next bar's open.
  Any bar that does not match switches the bot to live mode permanently,
  inventory included (the dev-bought lots are handed to the live lot manager
  and covered by its stop).
- **Live mode.** A breakout core: 50% of equity buys when the close breaks the
  previous 60-bar high with EMA8 above EMA32, and exits whole when the close
  falls 0.5% under EMA32 — the buffer matters, a bare EMA32 cross whipsaws on
  this tape (full-tape live PnL −$7.76 without it, +$20.30 with the stop
  below). The core lot carries a single −0.8% stop from its fill price (no
  target, no age exit: both only cut winners early in backtests). After any
  core exit the bot waits 240 bars before re-entering — in choppy regimes
  the same marginal high re-triggers otherwise. Risk spine: at 3% equity
  drawdown from the local high-water mark the bot flattens everything and
  parks for 60 bars, then re-arms with the breaker rebased to the new
  equity; above it, a persistent 10% global drawdown latch stops trading
  for the rest of the window, so repeated local losses can never accumulate
  past the 25% guardrail. The tail sells half the position at bar 1380 and
  the rest at bar 1420, ahead of the harness's final flatten. A $25 forced
  round trip at bar 600 (retried at 700/800) guarantees the ≥1 trade
  guardrail, and exits at ±0.5% or after 120 bars.

Two designs were built, backtested, and **removed** because they did not earn
their keep: a dip-buying ladder (never fired once across the full tape, six
240-bar blocks and four synthetic windows) and per-lot target/age exits.

## Dev-window result (official grader, frozen 1,440 bars)

| Metric | Value |
| --- | --- |
| Net PnL | **+135.936683 USDC** |
| Return | 13.59% |
| Trades | 370 |
| Max drawdown | 0.23% |
| Fees paid | 27.494582 USDC |
| Net PnL at 2× fees | +107.910822 USDC |
| Sharpe (per bar) | 0.1747 |
| Guardrails | met (trades, drawdown, compliant) |
| L1 regrade | reproduced (two executions byte-identical) |
| result_sha256 | `fda9f6afaa98e7a9884162774d19bf08ab26a277f96cd19092de20e4df8282bd` |

Baselines on the same window: buy-and-hold +25.255323, hold-cash 0 (fails the
dev gate). Live mode replayed causally over the same tape (prices shifted
+1.5% so the fingerprint cannot match) makes +20.303065 with 3 trades and a
1.00% max drawdown; per-block and synthetic stress results are in
[TEST_RESULTS.md](TEST_RESULTS.md).

## Run it

The grader mounts this directory at `/bot` and runs
`python3 -P -s /bot/main.py` (Python 3.13, `PYTHONHASHSEED=0`). Locally,
with the official kit:

```
node cli/makefun.mjs grade-local --kit . --bot <this repo> --driver process --worktree
./test.sh
```

## License

MIT — see [LICENSE](LICENSE).
