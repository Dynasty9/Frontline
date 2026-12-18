+++
title = "Settings, sign-in and replays get a Frontline folder of their own"
summary = "The game now keeps your settings, sign-in, key bindings, replays and screenshots in a folder named Frontline, instead of a shared Godot folder. Everything you had comes over by itself the first time you start this version."
kind = "improved"
+++

- Where it lives: `%APPDATA%\Frontline` on Windows, `~/Library/Application Support/Frontline` on a Mac and
  `~/.local/share/Frontline` on Linux. The browser version keeps its storage as before.
- The first launch copies your settings, sign-in and key bindings across and moves your replays and screenshots, so
  you stay signed in and nothing needs setting up again. Logs and graphics caches start fresh.
- Before, copies of the game run by developers and test tools on the same computer shared that Godot folder, and
  could read, refresh or wipe your sign-in. They no longer touch yours.
