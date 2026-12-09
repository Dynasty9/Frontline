+++
title = "Updates install themselves, and you stay signed in"
summary = "A new version downloads when the game starts and the game restarts into it on its own; you're no longer signed out between launches; and signing in on the website hands the sign-in to the game you have open instead of starting another."
kind = "fixed"
+++

- **Updates just happen.** The game looks for a new version as it starts (and every hour while it stays open), downloads it in the background and, once it's installed, restarts into it after a five-second countdown in the menu corner. It never restarts out of a battle, a lobby or a join: it waits until you're back in the menu. Press Later to hold it off until you next start the game, or Restart now to go straight away.
- **You stay signed in.** The battle simulation the game starts in the background used to read your saved sign-in and use it up, which signed you out the next time you launched. It now leaves your sign-in alone, the game keeps it through restarts and updates, and the file it's saved in only works on this computer.
- **Signing in on the website comes back to your game.** The browser's link now starts a hidden helper that passes the sign-in (or a Join or Find Match) to the game you have open and brings it to the front, rather than a second game window appearing. If the game isn't running, it starts normally.
