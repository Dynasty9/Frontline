+++
title = "Error and performance reports are kept until they're sent"
summary = "A report the game couldn't send (offline, or closed straight after a battle) now waits on disk and goes the next time it can, so the developers hear about every stutter and crash, once."
kind = "improved"
+++

- **Nothing lost on the way.** Error reports, crash reports and the battle summaries of how smoothly the game ran
  are written to disk first, and only leave once the server has them. Offline, or the game closed before a report
  went? It goes later that launch, or the next time you play.
- **Sent once.** Each report carries an id of its own, so one sent twice (its answer lost on the way back) is kept
  once.
- **Kept small.** At most 40 reports or 6 MB wait, none older than a fortnight, and switching a kind of report off
  in Settings means what's waiting of it never goes.
- The battle summaries now keep which views and parts of the simulation each stutter came from, and the battle's
  seed, so a stutter can be replayed and looked into.
