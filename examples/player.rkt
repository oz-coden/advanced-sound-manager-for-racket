#lang racket/base

(require racket/cmdline
         "../main.rkt")

;; Run with a local audio file. Input is line-oriented, including on Windows.
(define (player s)
  (displayln "play / pause / resume / stop / loop / volume (0..1) / quit")
  (sound-play! s)
  (let loop ()
    (printf "~a, loop ~a, volume ~a > " (sound-state s) (sound-loop? s) (sound-volume s))
    (flush-output)
    (define line (read-line (current-input-port) 'any))
    (unless (or (eof-object? line) (equal? line "quit"))
      (case line
        [("play") (sound-play! s)]
        [("pause") (sound-pause! s)]
        [("resume") (sound-resume! s)]
        [("stop") (sound-stop! s)]
        [("loop") (set-sound-loop! s (not (sound-loop? s)))]
        [else
         (define volume (string->number line))
         (if (and (real? volume) (<= 0 volume 1))
             (set-sound-volume! s volume)
             (displayln "Enter a command or a volume from 0 to 1."))])
      (loop))))

(module+ main
  (command-line #:args (path) (call-with-sound path player)))
