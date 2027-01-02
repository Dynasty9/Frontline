# Voices

The recordings here are computer-generated speech, made in December 2026 and January 2027. Most are ElevenLabs v4 preset
voices, through [Higgsfield](https://higgsfield.ai). The third Rebel's shouts, and what Overlord, Watchman, Mercer,
Lancer 6 and the cell leader say, were read by [Chatterbox](https://github.com/resemble-ai/chatterbox) (MIT) after
references that were themselves computer-generated (Seed Audio 1.5, and those ElevenLabs voices). No real person was
recorded for them, and none of the voices is meant to be anyone. The words are Frontline's own, from its scripts.

`tools/voices/` holds the cast, the script and the cutting (docs/DEVELOPMENT.md, "Voices"). `voices.json` says
where each line is in a voice's file.

| File | Who it is |
| --- | --- |
| `coalition_1` to `coalition_4` | Coalition soldiers |
| `rebels_1` to `rebels_4` | Rebel soldiers (`rebels_4` is also the Lookout) |
| `overlord`, `mercer`, `kilo`, `scout`, `lancer`, `assault` | The Coalition's radio and briefings |
| `watchman`, `cell_leader` | The Rebels' radio and briefings |
