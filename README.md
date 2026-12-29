# Advanced Sound Manager for Racket

[日本語](README.ja.md) · [Interactive example](examples/player.rkt) · [MIT license](LICENSE)

Play sound effects over background audio on Windows, macOS and Linux. Each sound has its own volume, playback position and loop setting. You can pause a loop, play another sound, and resume the first one where it left off.

## Install

Install [Racket](https://racket-lang.org/) and the native libraries for your platform. The library uses [libsndfile](https://libsndfile.github.io/libsndfile/) to decode files and [OpenAL Soft](https://openal-soft.org/) to mix and play them. No C compiler is needed.

| Platform | Native libraries |
| --- | --- |
| Debian / Ubuntu | `sudo apt install libopenal1 libsndfile1` |
| macOS with Homebrew | `brew install openal-soft libsndfile` |
| Windows x64 with [MSYS2](https://www.msys2.org/) | In UCRT64, run `pacman -S mingw-w64-ucrt-x86_64-openal mingw-w64-ucrt-x86_64-libsndfile`. Add `C:\msys64\ucrt64\bin` to the PATH used by Racket. |

Match the libraries to your Racket architecture. Restart DrRacket after changing PATH. Install the package directly from GitHub:

```sh
raco pkg install --auto https://github.com/oz-coden/advanced-sound-manager-for-racket.git
```

## Play a file

Save this as `play.rkt` and run `racket play.rkt "path/to/a sound.wav"`. The program waits for playback to finish and releases the sound even if the callback raises an exception.

```racket
#lang racket/base
(require advanced-sound-manager)

(call-with-sound (vector-ref (current-command-line-arguments) 0)
  (lambda (s) (sound-play! s #:wait? #t)))
```

In a game, keep the sounds around between events. Here is a short example with two local files.

```racket
#lang racket/base
(require advanced-sound-manager)

(call-with-sound "music.ogg" #:loop? #t #:volume 0.35
  (lambda (music)
    (call-with-sound "click.wav"
      (lambda (effect)
        (sound-play! music)
        (sound-play! effect #:wait? #t)
        (sound-pause! music)
        (set-sound-volume! music 0.6)
        (set-sound-loop! music #f)
        (sound-resume! music)
        (sleep 1)))))
```

For interactive controls, run `racket examples/player.rkt "path/to/sound.wav"` from a checkout. Enter `pause`, `resume`, `play`, `stop`, `loop`, a volume such as `0.3`, or `quit`.

## API

| Call | Behavior |
| --- | --- |
| `(make-sound path #:loop? loop? #:volume level)` | Returns a stopped sound. Both keywords are optional and default to `#f` and `1.0`. |
| `(call-with-sound path proc #:loop? loop? #:volume level)` | Calls `proc` with a sound and closes it when the callback exits. Leaving the callback stops any ongoing playback. |
| `(sound? value)` | Recognizes a sound, including a closed one. |
| `(sound-play! s #:wait? wait?)` | Starts from the beginning. Returns immediately by default. With `#:wait? #t`, waits until this play ends, stops, closes or is replaced by another play. Pausing keeps the caller waiting. |
| `(sound-pause! s)` / `(sound-resume! s)` | Pauses playback or resumes a paused sound. Resuming a stopped sound has no effect. |
| `(sound-stop! s)` | Stops playback and keeps the sound ready for reuse. |
| `(sound-state s)` | Returns `'stopped`, `'playing`, `'paused` or `'closed`. |
| `(sound-loop? s)` / `(set-sound-loop! s boolean)` | Reads or changes looping, including during playback. |
| `(sound-volume s)` / `(set-sound-volume! s level)` | Reads or changes linear gain from 0 to 1. |
| `(sound-close! s)` | Stops and frees this sound. Repeated closes are safe. After close, only `sound?`, `sound-state` and `sound-close!` accept the sound. |

## Lifetime and formats

- Keep a reference to each playing sound. Replaying the same handle restarts it. Create separate handles to overlap the same effect.
- A loop with `#:wait? #t` needs another thread to stop it or disable looping. Use the default nonblocking mode in an event handler.
- A sound holds decoded 16-bit mono or stereo PCM. One minute of stereo at 44.1 kHz uses about 10.1 MiB per sound, with additional temporary memory during loading. The limit is 256 MiB of decoded PCM per sound. Long files are loaded in full.
- Use PCM WAV for portability. Ogg Vorbis, FLAC and MP3 support depends on the installed libsndfile build. A missing file, decoding failure or unavailable output raises an exception.
- Use `sound-close!` or `call-with-sound` for predictable cleanup. Custodian shutdown and garbage collection provide backup cleanup. Closing the last sound releases the shared audio device.

## Migrating from the Windows version

Replace the two copied files with the package and use `(require advanced-sound-manager)`. Replace `(make-sound-manager path async? loop?)` with `(make-sound path #:loop? loop?)`. The old synchronous mode is now `(sound-play! s #:wait? #t)`. Use `sound-stop!`, `set-sound-loop!` and `sound-loop?` for the remaining controls.

## Development

From the repository root, run `raco test -x .` with the native libraries installed. Tests render generated PCM through the OpenAL Soft loopback mixer in memory. The CI matrix also runs a real-time playback test with `ALSOFT_DRIVERS=null`. No audio hardware or downloaded audio files are needed.
