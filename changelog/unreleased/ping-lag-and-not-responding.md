+++
title = "Ping, a lag warning and a notice when the host stops answering"
summary = "Turn on Ping in Settings to see your round trip to the host beside the frame rate. A lag warning now says when and why the battle lags, and a notice tells you when the host has stopped responding and when it's back."
kind = "new"

[[screenshots]]
file = "ping.jpg"
caption = "Ping beside the frame rate at the top right: LOCAL in a solo battle, whose simulation runs on your computer"

[[screenshots]]
file = "not-responding.jpg"
caption = "The notice when the battle's simulation stops answering, with how long it has been"
+++

- **Ping** (Settings > Display) shows your round trip to the host in milliseconds, with four signal bars, beside the frame rate. In a solo battle it reads LOCAL (the battle's simulation runs on your computer), and HOST when you host.
- **LAG** comes up on the same line whenever the battle lags, whatever the settings, and says why: the host can't keep up, updates are arriving far apart, packets are being lost, or the round trip is slow or jumping about.
- **Host not responding** appears across the top of the screen when nothing has come from the host for 3 seconds, with how long it's been, and **Connection restored** when it answers again. A solo battle's own simulation is watched the same way.
