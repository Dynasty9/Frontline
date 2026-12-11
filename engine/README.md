# Engine patches

`portable-math.patch` applies to Godot `4.7.2-stable`. It makes Godot's maths
come out the same to the last bit on Windows, Linux, macOS and the web, so a
battle replayed from its orders on one comes out as it was played on another
(docs/REPLAYS.md, "Across computers"):

- `core/math/portable_math.h`: sin, cos, tan, asin, acos, atan, atan2, exp, log,
  pow and the rest from + - * /, floor, sqrt, ldexp and frexp only (fdlibm/musl
  algorithms), which IEEE 754 makes exact everywhere.
- `core/math/math_funcs.h` routes `Math::` (and so GDScript's built-ins, Basis,
  Vector rotations, rotation.y...) to it; `core/math/basis.cpp`'s Euler angles too.
- Jolt is compiled in its `JPH_CROSS_PLATFORM_DETERMINISTIC` mode.

Godot already builds with `-ffp-contract=off` (GCC, Clang) and `/fp:strict` (MSVC).
`.github/workflows/portable-engine.yml` builds it on Linux and Windows and
compares the replay fixture played on each.

To refresh the patch after editing a Godot checkout at that tag:
`git add -N core/math/portable_math.h && git diff > portable-math.patch`.
