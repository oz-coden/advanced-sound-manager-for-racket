#lang racket/base

(require ffi/unsafe/atomic
         ffi/unsafe/custodian
         "private/decode.rkt"
         "private/openal.rkt")

(provide make-sound sound? call-with-sound
         sound-play! sound-pause! sound-resume! sound-stop! sound-close!
         sound-state sound-loop? set-sound-loop! sound-volume set-sound-volume!)

;; The native mixer runs on its own thread. Only state transitions are atomic.
;; Neither file decoding nor the wait for playback holds the Racket scheduler.
(struct sound ([voice #:mutable] [looping? #:mutable] [gain #:mutable]
               [generation #:mutable] [unregister #:mutable]))

(define (check-volume who v)
  (unless (and (real? v) (<= 0 v 1))
    (raise-argument-error who "real number in [0, 1]" v))
  (exact->inexact v))

(define (check-sound who s)
  (unless (sound? s) (raise-argument-error who "sound?" s)))

(define (with-voice who s proc)
  (check-sound who s)
  (call-as-atomic
   (lambda ()
     (define v (sound-voice s))
     (unless v (error who "sound is closed"))
     (proc v))))

;; Used by explicit close, custodian shutdown and the GC. Never capture the
;; sound in a finalizer, and retire the handle before freeing the native data.
(define (release! s)
  (define v (sound-voice s))
  (when v
    (set-sound-voice! s #f)
    (set-sound-unregister! s #f)
    (close-voice v)))

(define (make-sound path #:loop? [loop? #f] #:volume [volume 1.0])
  (unless (path-string? path)
    (raise-argument-error 'make-sound "path-string?" path))
  (unless (boolean? loop?)
    (raise-argument-error 'make-sound "boolean?" loop?))
  (define gain (check-volume 'make-sound volume))
  (define audio (decode-file (path->complete-path path)))
  (call-as-atomic
   (lambda ()
     (define s (sound (open-voice audio loop? gain) loop? gain 0 #f))
     (register-finalizer-and-custodian-shutdown
      s release! #:at-exit? #t
      #:custodian-available (lambda (unregister) (set-sound-unregister! s unregister))
      #:custodian-unavailable
      (lambda (_)
        (release! s)
        (error 'make-sound "custodian has shut down")))
     s)))

(define (sound-close! s)
  (check-sound 'sound-close! s)
  (call-as-atomic
   (lambda ()
     (when (sound-unregister s) ((sound-unregister s) s))
     (release! s))))

(define (call-with-sound path proc #:loop? [loop? #f] #:volume [volume 1.0])
  (unless (and (procedure? proc) (procedure-arity-includes? proc 1))
    (raise-argument-error 'call-with-sound "(procedure-arity-includes/c 1)" proc))
  (define s #f)
  (dynamic-wind
   (lambda () (set! s (make-sound path #:loop? loop? #:volume volume)))
   (lambda () (proc s))
   (lambda () (sound-close! s))))

(define (sound-state s)
  (check-sound 'sound-state s)
  (call-as-atomic
   (lambda ()
     (if (sound-voice s) (voice-state (sound-voice s)) 'closed))))

(define (sound-play! s #:wait? [wait? #f])
  (unless (boolean? wait?)
    (raise-argument-error 'sound-play! "boolean?" wait?))
  (define generation
    (with-voice 'sound-play! s
      (lambda (v)
        (play-voice v)
        (set-sound-generation! s (add1 (sound-generation s)))
        (sound-generation s))))
  ;; A later play starts a new generation. The old caller must not wait
  ;; for the replacement, which might loop indefinitely.
  (when wait?
    (let wait ()
      (when (call-as-atomic
             (lambda ()
               (and (= generation (sound-generation s))
                    (sound-voice s)
                    (memq (voice-state (sound-voice s)) '(playing paused)))))
        (sleep 0.01)
        (wait)))))

(define (sound-pause! s) (with-voice 'sound-pause! s pause-voice))
(define (sound-resume! s) (with-voice 'sound-resume! s resume-voice))
(define (sound-stop! s) (with-voice 'sound-stop! s stop-voice))

(define (sound-loop? s)
  (with-voice 'sound-loop? s (lambda (_) (sound-looping? s))))

(define (set-sound-loop! s loop?)
  (unless (boolean? loop?)
    (raise-argument-error 'set-sound-loop! "boolean?" loop?))
  (with-voice 'set-sound-loop! s
    (lambda (v)
      (set-voice-loop! v loop?)
      (set-sound-looping?! s loop?))))

(define (sound-volume s)
  (with-voice 'sound-volume s (lambda (_) (sound-gain s))))

(define (set-sound-volume! s volume)
  (define gain (check-volume 'set-sound-volume! volume))
  (with-voice 'set-sound-volume! s
    (lambda (v)
      (set-voice-volume! v gain)
      (set-sound-gain! s gain))))
