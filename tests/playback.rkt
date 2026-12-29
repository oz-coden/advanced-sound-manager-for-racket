#lang racket/base

(require rackunit
         "../main.rkt"
         (only-in (submod "../private/openal.rkt" test-support) open-output)
         "audio.rkt")

(define (level [n 1024]) (loudness (render n)))

(define (wait-for-playing s)
  (define limit (+ 2000 (current-inexact-monotonic-milliseconds)))
  (let loop ()
    (unless (eq? 'playing (sound-state s))
      (when (> (current-inexact-monotonic-milliseconds) limit)
        (error 'playback "playback did not start"))
      (sleep 0.001)
      (loop))))

(define (check-playback)
  (test-case "pause keeps the cursor, resume continues it, play restarts"
    (call-with-sound "stereo.wav"
      (lambda (s)
        (check-true (sound? s))
        (check-eq? (sound-state s) 'stopped)
        (sound-resume! s)
        (check-eq? (sound-state s) 'stopped)
        (sound-play! s)
        (define quiet (level))
        (check-true (> quiet 1000))
        (check-true (> (level 2048) (* 2 quiet)))
        (sound-pause! s)
        (check-eq? (sound-state s) 'paused)
        (check-true (< (level) 5))
        (sound-resume! s)
        (check-true (> (level) (* 2 quiet)))
        (sound-play! s)
        (check-= (level) quiet 30)
        (render 4800)
        (check-eq? (sound-state s) 'stopped)
        (sound-resume! s)
        (check-eq? (sound-state s) 'stopped)))
    (check-false (mixer-open?)))

  (test-case "independent sources mix, change gain and close separately"
    (call-with-sound "stereo.wav" #:loop? #t
      (lambda (a)
        (sound-play! a)
        (define full (level))
        (set-sound-volume! a 1/2)
        (check-= (sound-volume a) 0.5 0.0001)
        (check-= (level) (/ full 2) 30)
        (call-with-sound "stereo.wav" #:volume 0.5
          (lambda (b)
            (sound-play! a)
            (sound-play! b)
            (check-= (level) full 30)
            (sound-stop! b)
            (check-eq? (sound-state b) 'stopped)
            (check-= (level) (/ full 2) 30)
            (sound-play! b)))
        (check-eq? (sound-state a) 'playing)
        (set-sound-volume! a 0)
        (check-true (< (level) 5))
        (sound-stop! a)
        (check-eq? (sound-state a) 'stopped)))
    (check-false (mixer-open?)))

  (test-case "switch looping during playback without restarting the clip"
    (call-with-sound "音 test.wav"
      (lambda (s)
        (check-false (sound-loop? s))
        (sound-play! s)
        (define quiet (level))
        (set-sound-loop! s #t)
        (check-true (sound-loop? s))
        (check-true (> (level 2048) (* 2 quiet)))
        (check-= (level (+ 4800 2752)) quiet 50)
        (check-eq? (sound-state s) 'playing)
        (set-sound-loop! s #f)
        (render 4800)
        (check-eq? (sound-state s) 'stopped))))

  (test-case "invalid options and broken files never open an output"
    (for ([path '("missing.wav" "bad.wav" "surround.wav")])
      (check-exn exn:fail? (lambda () (make-sound path))))
    (for ([volume (list -0.1 1.01 +inf.0 +nan.0 "loud")])
      (check-exn exn:fail:contract? (lambda () (make-sound "stereo.wav" #:volume volume))))
    (check-exn exn:fail:contract? (lambda () (make-sound "stereo.wav" #:loop? 1)))
    (check-false (mixer-open?)))

  (test-case "a failed open releases resources and allows a retry"
    (parameterize ([open-output (lambda () (values #f #f))])
      (check-exn #rx"could not open an audio output" (lambda () (make-sound "stereo.wav"))))
    (check-false (mixer-open?))
    (define c (make-custodian))
    (custodian-shutdown-all c)
    (parameterize ([current-custodian c])
      (check-exn #rx"custodian has shut down" (lambda () (make-sound "stereo.wav"))))
    (check-false (mixer-open?))
    (call-with-sound "stereo.wav"
      (lambda (s)
        (sound-play! s)
        (check-true (> (level) 1000))))
    (check-false (mixer-open?)))

  (test-case "close is idempotent and all playback controls reject a closed sound"
    (define s (make-sound "stereo.wav"))
    (sound-play! s)
    (sound-close! s)
    (sound-close! s)
    (check-eq? (sound-state s) 'closed)
    (for ([op (list sound-play! sound-stop! sound-pause! sound-resume!
                    sound-volume sound-loop?
                    (lambda (s) (set-sound-volume! s 0.5))
                    (lambda (s) (set-sound-loop! s #t)))])
      (check-exn #rx"closed" (lambda () (op s))))
    (check-false (mixer-open?)))

  (test-case "exceptions and custodian shutdown release live sources"
    (check-exn #rx"expected failure"
               (lambda ()
                 (call-with-sound "stereo.wav"
                   (lambda (s) (sound-play! s) (error 'test "expected failure")))))
    (check-false (mixer-open?))
    (define c (make-custodian))
    (define s (parameterize ([current-custodian c])
                (make-sound "音 test.wav" #:loop? #t)))
    (sound-play! s)
    (custodian-shutdown-all c)
    (check-eq? (sound-state s) 'closed)
    (check-false (mixer-open?)))

  (test-case "blocking playback waits across pause but never follows a replacement"
    (for ([end (list (lambda (s) (render 4900)) sound-stop! sound-close! sound-play!)])
      (call-with-sound "stereo.wav"
        (lambda (s)
          (define done (make-semaphore))
          (thread (lambda () (sound-play! s #:wait? #t) (semaphore-post done)))
          (wait-for-playing s)
          (sound-pause! s)
          (render 6000)
          (check-false (sync/timeout 0.03 done))
          (sound-resume! s)
          (end s)
          (check-not-false (sync/timeout 2 done)))))
    (check-false (mixer-open?))))

(module+ test
  (with-audio-fixtures
   (lambda ()
     (with-loopback check-playback)
     ;; Also exercise the production device path on headless CI.
     (when (equal? (getenv "ALSOFT_DRIVERS") "null")
       (test-case "real-time playback finishes on the null output"
         (call-with-sound "音 test.wav"
           (lambda (s)
             (sound-play! s #:wait? #t)
             (check-eq? (sound-state s) 'stopped))))))))
