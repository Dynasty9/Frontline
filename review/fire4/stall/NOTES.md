Near view, 1728x1080, Cinematic, Apple M4 Pro, FL_DEBUG_PIPES=1. Old is 82a5d89, new is eb0689e.
Cold runs started with the Metal caches and shader_cache moved aside. t is battle time.

| Run | Worst frame | At t | Next worst | At t |
| --- | --- | --- | --- | --- |
| Old, cold | 7163 ms | 0.27 | 4006 ms | 0.67 |
| New, cold | 7534 ms | 0.27 | 3148 ms | 0.67 |
| New, first run on the normal caches | 2009 ms | 0.67 | 103 ms | 0.70 |
| New, warm 1 | 43 ms | 15.07 | 43 ms | 12.40 |
| New, warm 2 | 43 ms | 12.40 | 43 ms | 15.07 |

Pipelines compiled at the two stalls, the same in both builds when cold: surface +5 and
specialization +9 at 0.27; surface +2 and specialization +1 at 0.67. None at draw time.
The *_pipes.txt files hold every FL_DEBUG_PIPES line.
