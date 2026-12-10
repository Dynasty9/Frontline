+++
title = "Battles no longer fill your disk"
summary = "The game stopped saving a full recording of every battle you play. Each one ran to megabytes, and over many battles they added up to gigabytes in the game's folder."
kind = "fixed"
+++

- Recordings already saved stay where they are: the game's data folder (on Windows `%APPDATA%\Godot\app_userdata\Frontline\replays`). Delete that folder to get the space back.
- Battles you host aren't shown live on the website's Watch page for now, since that view came from the same recording.
- Replays that take kilobytes rather than megabytes are on the way.
