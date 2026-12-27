# What integer metadata costs to keep and replace

Use this standalone Godot project to compare a dictionary with pages of
128 packed integers. Dense keys use less memory in pages, but updates take
longer. Widely spaced keys can cost much more. Keep the dictionary in the
game until a candidate handles both cases well.

## Run on Linux x86-64

Use the Godot 4.8 editor (assertions enabled), Python 3.12 and the repository's
Rust toolchain. From a clean checkout, build with the locked dependencies.
Choose an empty output directory so existing logs are never overwritten.

```sh
export GODOT=/absolute/path/to/Godot_v4.8-stable_linux.x86_64
python tools/machine_queue.py run build --label "metadata native" -- python tools/build_native.py
runner="$PWD/tools/metadata_bench/run.py"
out=$(mktemp -d)
echo "$out"
(cd "$out" && python "$runner")
```

The runner compares the staged library with the local release build and the
copy loaded by the fixture. The PIN line records the commit, native tree,
lockfile blob and SHA-256 digests of library and editor. Rebuild when changing
revisions. Matching local files alone cannot identify stale builds.

Each process loads an empty scene with the extension registered. No game
scene, graph or network is involved. Both implementations see the same IDs.
The fixture checks 2,000 seeded updates against a dictionary and verifies
each scale run separately. It checks key membership, existing-key reads,
missing values (-1), zero, erasure, overwrites and reinsertion. It assumes
nonnegative int32 values and positive int64 IDs. Keys at or above 2^50 use
a separate dictionary. Enumeration order is outside this comparison.

## Interpret the results

The [memory census](../../docs/scaling/navigation-memory.md) estimates about
37 MB for three tables at 96 bytes per pair. Three times 128,000 entries
approximates that estimate. The second fixture scales the count by 2.25.
These are synthetic sizes. Neither a live ID distribution nor the total
memory of a running host was measured.

Four pairs alternate execution order at each size. Each process runs one
implementation. The runner reports medians and saves two logs. To repeat the
summary, run `python /path/to/tools/metadata_bench/summarize.py` from the
output directory.

* **raw.txt** records initial width per table, whether pages were used,
  stage, live count, summed permanent high-water marks, retained Godot bytes
  above the empty fixture, stage microseconds, pages, slots and temporary
  entries in the fallback. Each stage covers all three tables. After dense
  fill, each gets 64 temporary IDs. Turnover drops those IDs and replaces
  every permanent ID with a higher one. Fragmentation keeps every 32nd new
  ID. Finally the tables are emptied. Validation runs outside stage timings.
* **tails.txt** records width, implementation, stage, operation, sample count
  and nearest-rank p50/p95/p99/max microseconds per 64 operations. Each
  trial uses one table. Temporary writes and erases repeat 512 times.
  Turnover alternates 64 erases with 64 writes. The drain times the halfway
  erase separately to detect a table-wide rebuild. That row has one sample
  per run at microsecond resolution. The isolated row measures additional
  bytes for 4,096 permanent keys spaced 4,099 apart in a new table.

## Reference measurements

Godot 4.8 stable 6b1d9928d, Linux x86-64, source 12f1761. Retained memory
after turnover uses decimal MB. Times include GDScript dispatch.

| Entries per table | Dictionary MB | Pages MB | Dictionary turnover ms | Pages turnover ms |
| ---: | ---: | ---: | ---: | ---: |
| 128,000 | 31.65 | 3.50 | 109 | 526 |
| 288,000 | 69.45 | 7.86 | 284 | 1,183 |

At 288,000 entries the median p99 for 64 turnover writes rose from
40.5 to 137.5 µs and for 64 erases from 38.5 to 154.5 µs. The halfway erase
took 0–2 µs. The isolated keys cost 0.34 MB in a dictionary and 4.69 MB
in pages because each occupied a separate page.
