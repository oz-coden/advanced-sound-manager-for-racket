# Advanced Sound Manager for Racket

[English](README.md) · [操作例](examples/player.rkt) · [MITライセンス](LICENSE)

Windows、macOS、Linuxで、BGMを流しながら効果音を鳴らせるRacket用ライブラリです。音ごとに再生位置、音量、ループの設定を持ちます。BGMだけを一時停止し、効果音を鳴らしてから元の位置で再開することもできます。

## 導入

[Racket](https://racket-lang.org/) と、音声ファイルを読み込む [libsndfile](https://libsndfile.github.io/libsndfile/)、複数の音をミックスして再生する [OpenAL Soft](https://openal-soft.org/) を使います。Cコンパイラは不要です。

| 環境 | 音声ライブラリの導入方法 |
| --- | --- |
| Debian / Ubuntu | `sudo apt install libopenal1 libsndfile1` |
| macOS / Homebrew | `brew install openal-soft libsndfile` |
| Windows x64 / [MSYS2](https://www.msys2.org/) | UCRT64で `pacman -S mingw-w64-ucrt-x86_64-openal mingw-w64-ucrt-x86_64-libsndfile` を実行し、Racketから参照できるように `C:\msys64\ucrt64\bin` をPATHに追加します。 |

音声ライブラリとRacketのCPUアーキテクチャをそろえてください。PATHを変更した場合はDrRacketを再起動します。次のコマンドでGitHubからパッケージをインストールできます。

```sh
raco pkg install --auto https://github.com/oz-coden/advanced-sound-manager-for-racket.git
```

## 音を鳴らす

次のコードを `play.rkt` に保存し、`racket play.rkt "音声ファイル.wav"` を実行します。再生が終わるまで待ち、処理を抜けるときに音を解放します。途中で例外が発生した場合も解放されます。

```racket
#lang racket/base
(require advanced-sound-manager)

(call-with-sound (vector-ref (current-command-line-arguments) 0)
  (lambda (s) (sound-play! s #:wait? #t)))
```

### BGMと効果音を重ねる

手元にある2つのファイルを指定してください。この例では、BGMを流しながら効果音の終了を待ちます。その後、BGMを一時停止して音量とループ設定を変え、続きから1秒間再生します。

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

操作を試すにはリポジトリのルートで `racket examples/player.rkt "音声ファイル.wav"` を実行します。`pause`、`resume`、`play`、`stop`、`loop`、音量を表す数値（例 `0.3`）のいずれかを入力してEnterを押します。`quit` で終了します。

## API

| 呼び出し | 動作 |
| --- | --- |
| `(make-sound path #:loop? loop? #:volume level)` | ファイルを読み込み、停止状態の音を返します。キーワード引数は省略でき、既定値は順に `#f`、`1.0` です。 |
| `(call-with-sound path proc #:loop? loop? #:volume level)` | 音を引数にして `proc` を実行します。処理を抜けると再生中でも停止し、解放します。 |
| `(sound? value)` | このライブラリの音かを判定します。解放済みの音でも `#t` です。 |
| `(sound-play! s #:wait? wait?)` | 先頭から再生します。通常はすぐに戻ります。`#:wait? #t` では再生終了、停止、解放、次の再生開始のいずれかまで待ちます。一時停止中も待ち続けます。 |
| `(sound-pause! s)` / `(sound-resume! s)` | 一時停止と、止めた位置からの再開です。停止状態で再開しても音は鳴りません。 |
| `(sound-stop! s)` | 再生を止めます。読み込んだ音は再利用できます。 |
| `(sound-state s)` | `'stopped`、`'playing`、`'paused`、`'closed` のいずれかを返します。 |
| `(sound-loop? s)` / `(set-sound-loop! s boolean)` | ループ設定を取得、変更します。再生中にも切り替えられます。 |
| `(sound-volume s)` / `(set-sound-volume! s level)` | 音量を取得、変更します。振幅に掛ける倍率を0から1の範囲で指定します。 |
| `(sound-close! s)` | 音を止めて解放します。何度呼んでも安全です。解放後に使えるのは `sound?`、`sound-state`、`sound-close!` だけです。 |

## 音声形式とメモリ

- 再生中は音への参照を保持してください。同じ音に対して再度 `sound-play!` を呼ぶと先頭に戻ります。同じ効果音を重ねるには複数の音を作ります。
- ループ中に `#:wait? #t` を使うと、別のスレッドから停止するかループを解除するまで戻りません。画面のイベント処理では既定の非同期再生が便利です。
- ファイル全体を16ビットのモノラルまたはステレオPCMに展開します。44.1 kHzのステレオで1分あたり約10.1 MiBを使い、読み込み中は一時的にさらにメモリが必要です。展開後の容量は1つの音につき256 MiBまでです。
- 複数の環境で同じファイルを使う場合はPCM WAVが無難です。Ogg Vorbis、FLAC、MP3への対応は導入したlibsndfileのビルドによります。ファイルがない、読み込めない、再生先が開けないといった場合は例外が発生します。
- 使い終わったら `sound-close!` で閉じるか、`call-with-sound` で使う範囲を指定してください。カストディアンの終了時やガベージコレクション時にも解放されます。最後の音を閉じると共有の再生デバイスも閉じます。

## 旧Windows版からの移行

パッケージを導入し、読み込みを `(require advanced-sound-manager)` に変更します。以前の `(make-sound-manager path async? loop?)` は `(make-sound path #:loop? loop?)` に置き換えます。再生完了まで待つ場合は `(sound-play! s #:wait? #t)` を使います。停止は `sound-stop!`、ループの変更と取得は `set-sound-loop!` と `sound-loop?` で行います。

## テスト

リポジトリのルートで `raco test -x .` を実行します。テスト用のPCMを生成し、OpenAL Softのループバック機能を使ってメモリ上で出力波形を検査します。CIでは `ALSOFT_DRIVERS=null` を指定した実時間再生も検査します。スピーカーや音声素材のダウンロードは不要です。
