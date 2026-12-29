#lang racket/base

(require ffi/unsafe
         ffi/unsafe/define
         "decode.rkt"
         "library.rkt")

(provide open-voice close-voice voice-state
         play-voice pause-voice resume-voice stop-voice
         set-voice-loop! set-voice-volume!)

(define al
  (load-library '("libopenal-1.dll" "soft_oal.dll" "OpenAL32.dll")
                '("openal-soft/lib/libopenal.1.dylib")
                '("libopenal.so.1" "libopenal.1.dylib")))
(define-ffi-definer define-al al #:default-make-fail make-not-available)
(define-al alcOpenDevice (_fun _pointer -> _pointer))
(define-al alcCloseDevice (_fun _pointer -> _int8))
(define-al alcCreateContext (_fun _pointer _pointer -> _pointer))
(define-al alcDestroyContext (_fun _pointer -> _void))
(define-al alcGetThreadContext (_fun -> _pointer))
(define-al alcSetThreadContext (_fun _pointer -> _int8))
(define-al alGetError (_fun -> _int))
(define-al alGenSources (_fun (_int = 1) (v : (_ptr o _uint)) -> _void -> v))
(define-al alGenBuffers (_fun (_int = 1) (v : (_ptr o _uint)) -> _void -> v))
(define-al alDeleteSources (_fun (_int = 1) (_ptr i _uint) -> _void))
(define-al alDeleteBuffers (_fun (_int = 1) (_ptr i _uint) -> _void))
(define-al alBufferData (_fun _uint _int _bytes _int _int -> _void))
(define-al alGetSourcei (_fun _uint _int (v : (_ptr o _int)) -> _void -> v))
(define-al alSourcei (_fun _uint _int _int -> _void))
(define-al alSourcef (_fun _uint _int _float -> _void))
(define-al alSourcePlay (_fun _uint -> _void))
(define-al alSourcePause (_fun _uint -> _void))
(define-al alSourceStop (_fun _uint -> _void))
(define-al alSourceRewind (_fun _uint -> _void))

(define AL_LOOPING #x1007)
(define AL_BUFFER #x1009)
(define AL_GAIN #x100A)
(define AL_SOURCE_STATE #x1010)
(define AL_FORMAT_MONO16 #x1101)
(define AL_FORMAT_STEREO16 #x1103)

;; The manager serializes access in atomic mode. Every active sound owns a
;; separate source and buffer on one mixer. Release the device with the last one.
(struct mixer (device context [count #:mutable]))
(struct voice (source buffer))
(define current-mixer #f)
(define open-output (make-parameter (lambda () (values (alcOpenDevice #f) #f))))

(define (open-mixer)
  (unless al
    (error 'make-sound-manager "could not load OpenAL Soft (see README for installation)"))
  (define-values (device attributes) ((open-output)))
  (unless device (error 'make-sound-manager "OpenAL Soft could not open an audio output"))
  (define context (alcCreateContext device attributes))
  (unless context
    (alcCloseDevice device)
    (error 'make-sound-manager "OpenAL Soft could not create a playback context"))
  (mixer device context 0))

(define (release-if-idle!)
  (when (zero? (mixer-count current-mixer))
    (alcDestroyContext (mixer-context current-mixer))
    (alcCloseDevice (mixer-device current-mixer))
    (set! current-mixer #f)))

;; Keep any context owned by another OpenAL user intact, even on errors.
(define (with-context proc)
  (define previous (alcGetThreadContext))
  (dynamic-wind
   (lambda ()
     (when (zero? (alcSetThreadContext (mixer-context current-mixer)))
       (error 'sound-manager "could not activate the OpenAL context")))
   proc
   (lambda () (alcSetThreadContext previous))))

(define (check-al! op)
  (define code (alGetError))
  (unless (zero? code)
    (error 'sound-manager "~a failed (OpenAL error 0x~x)" op code)))

(define (open-voice audio loop? gain)
  (unless current-mixer (set! current-mixer (open-mixer)))
  (dynamic-wind
   void
   (lambda ()
     (with-context
      (lambda ()
        (define source #f)
        (define buffer #f)
        (with-handlers ([exn:fail?
                         (lambda (exn)
                           (when source (alDeleteSources source))
                           (when buffer (alDeleteBuffers buffer))
                           (raise exn))])
          (define samples (clip-pcm audio))
          (define (allocate gen what)
            (define id (gen))
            (check-al! what)
            id)
          (set! buffer (allocate alGenBuffers 'alGenBuffers))
          (alBufferData buffer
                        (if (= 1 (clip-channels audio)) AL_FORMAT_MONO16 AL_FORMAT_STEREO16)
                        samples (bytes-length samples) (clip-rate audio))
          (check-al! 'alBufferData)
          (set! source (allocate alGenSources 'alGenSources))
          (alSourcei source AL_BUFFER buffer)
          (alSourcei source AL_LOOPING (if loop? 1 0))
          (alSourcef source AL_GAIN gain)
          (check-al! 'initialize-source)
          (set-mixer-count! current-mixer (add1 (mixer-count current-mixer)))
          (voice source buffer)))))
   release-if-idle!))

(define (close-voice v)
  (dynamic-wind
   void
   (lambda ()
     (with-context
      (lambda ()
        ;; Deleting the source stops it and detaches the buffer.
        (alDeleteSources (voice-source v))
        (alDeleteBuffers (voice-buffer v))
        (check-al! 'close))))
   (lambda ()
     (set-mixer-count! current-mixer (sub1 (mixer-count current-mixer)))
     (release-if-idle!))))

(define (control v op fn . args)
  (with-context
   (lambda ()
     (define result (apply fn (voice-source v) args))
     (check-al! op)
     result)))

(define (voice-state v)
  (case (control v 'state alGetSourcei AL_SOURCE_STATE)
    [(#x1011 #x1014) 'stopped] ; initial or stopped
    [(#x1012) 'playing]
    [(#x1013) 'paused]
    [else (error 'sound-manager "unknown playback state")]))

(define (play-voice v)
  (control v 'rewind alSourceRewind)
  (control v 'play alSourcePlay))

(define (pause-voice v) (control v 'pause alSourcePause))
(define (resume-voice v)
  (when (eq? (voice-state v) 'paused) (control v 'resume alSourcePlay)))
(define (stop-voice v) (control v 'stop alSourceStop))
(define (set-voice-loop! v value)
  (control v 'loop alSourcei AL_LOOPING (if value 1 0)))
(define (set-voice-volume! v volume)
  (control v 'volume alSourcef AL_GAIN volume))

(module+ test-support
  (provide al open-output mixer-open?)
  (define (mixer-open?) (and current-mixer #t)))
