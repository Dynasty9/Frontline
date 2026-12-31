Near view, 1728x1080, Cinematic, Apple M4 Pro. Old is 82a5d89, new is 6e27ae4.
Medians over the 10 s measured stretch, in ms.

| Pair | Old GPU | New GPU | Old frame | New frame |
| --- | --- | --- | --- | --- |
| 1 | 30.16 | 30.76 | 35.03 | 35.48 |
| 2 | 29.67 | 31.52 | 34.37 | 36.89 |
| 3 | 31.04 | 32.94 | 35.87 | 37.66 |
| 4 | 29.57 | 31.51 | 34.57 | 36.55 |

Pair 1 is the third attempt. In the first two, and in the warm-up run before the
third, the new build stalled for 1.4 to 2.2 s and measured the opening seconds of
the scene instead. Those readings are in set_aside/.
