# Optional announcer clips

`voice.gd` can play six optional local clips from `res://audio/voices/`:
`intro.mp3`, `round_1.mp3`, `round_2.mp3`, `round_3.mp3`, `ko.mp3`, and
`decision.mp3`. If a clip is missing or empty, `say(event)` returns quietly.

The baker uses Python's standard library and the official ElevenLabs Create
Speech endpoint. It sends `POST /v1/text-to-speech/{voice_id}` with the
`xi-api-key` header and requests `mp3_44100_128` output. See the
[ElevenLabs Create Speech API](https://elevenlabs.io/docs/api-reference/text-to-speech/convert).

## Preview without network access

From the project root:

```powershell
python tools/bake_voices.py --dry-run
```

This reports the missing clips and planned character count. It does not read a
key, open a network connection, or spend account credits. The default command
without `--generate` is also preview-only.

## Bake clips on a local machine

Set `ELEVENLABS_VOICE_ID`, or pass `--voice-id`. Then run:

```powershell
python tools/bake_voices.py --generate --voice-id YOUR_VOICE_ID
```

The tool asks for an interactive confirmation before sending any request. If
`ELEVENLABS_API_KEY` is absent, Python's hidden `getpass` prompt accepts it for
that process only. The key is never written to a file, command history, game
asset, or output log. The optional `tools/bake_voices.cmd` launcher forwards
arguments to Python and keeps the same hidden prompt behavior.

Existing clips are cached and skipped. Use `--force` to regenerate them. Clip
files are written atomically, so a failed request cannot leave a partial MP3.
Each missing event is one API request; the script displays the number of
requests and characters before asking for confirmation. No API requests were
made while implementing or testing this workflow.

## Original text used for baking

- `intro`: Welcome to the Harbor Fight League. Live from the cage, this is CAGEBOUND. The fighters are ready. Let's get to it.
- `round_1`: The referee calls them to the center. Round one. Touch gloves and come out fighting.
- `round_2`: Round two is about to begin. Fighters, ready up.
- `round_3`: This is the third and final round. Leave nothing in reserve.
- `ko`: The referee steps in. That's the stoppage. The bout is over.
- `decision`: After three rounds, the judges have reached a decision. Give both fighters a hand.

## Checks

```powershell
python tools/bake_voices.py --dry-run
& "$HOME\AppData\Local\Programs\Godot\Godot_v4.8-stable_win64_console.exe" --headless --check-only --script voice.gd
```
