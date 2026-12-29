#lang racket/base

(require ffi/unsafe
         ffi/unsafe/define
         racket/file
         (submod "../private/openal.rkt" test-support))

(provide with-audio-fixtures with-loopback render mixer-open? loudness)

;; A two-level PCM test signal. Its two halves let a test distinguish a
;; real resume from a restart without relying on wall-clock timing.
(define (write-wave path channels)
  (define (u16 n) (integer->integer-bytes n 2 #f #f))
  (define (u32 n) (integer->integer-bytes n 4 #f #f))
  (define (block level)
    (apply bytes-append
           (for/list ([frame (in-range 2400)])
             (integer->integer-bytes
              (if (even? (quotient frame 24)) level (- level)) 2 #t #f))))
  (define samples (bytes-append (block 3000) (block 9000)))
  (define size (* channels (bytes-length samples)))
  (call-with-output-file path
    (lambda (out)
      (write-bytes
       (bytes-append #"RIFF" (u32 (+ 36 size)) #"WAVEfmt " (u32 16)
                     (u16 1) (u16 channels) (u32 48000)
                     (u32 (* channels 96000)) (u16 (* channels 2)) (u16 16)
                     #"data" (u32 size)) out)
      (for ([i (in-range 0 (bytes-length samples) 2)])
        (for ([_ (in-range channels)]) (write-bytes samples out i (+ i 2)))))))

(define (with-audio-fixtures proc)
  (define dir (make-temporary-file "audio~a" 'directory))
  (dynamic-wind
   void
   (lambda ()
     (parameterize ([current-directory dir])
       (write-wave "音 test.wav" 1)
       (write-wave "stereo.wav" 2)
       (write-wave "surround.wav" 3)
       (display-to-file "not a sound" "bad.wav")
       (proc)))
   (lambda () (delete-directory/files dir))))

;; A real OpenAL Soft mixer with a caller-controlled sample clock.
(define-ffi-definer define-al al)
(define-al alcLoopbackOpenDeviceSOFT (_fun _pointer -> _pointer))
(define-al alcRenderSamplesSOFT (_fun _pointer _bytes _int -> _void))
(define device (make-parameter #f))

(define (with-loopback proc)
  (define (open)
    (device (alcLoopbackOpenDeviceSOFT #f))
    (values (device)
            (list->cblock '(#x1007 48000     ; ALC_FREQUENCY
                            #x1990 #x1501    ; ALC_STEREO_SOFT
                            #x1991 #x1402    ; ALC_SHORT_SOFT
                            0) _int)))
  (parameterize ([open-output open] [device #f]) (proc)))

(define (render frames)
  (unless (and (device) (mixer-open?)) (error 'render "no loopback device"))
  (define pcm (make-bytes (* 4 frames)))
  (alcRenderSamplesSOFT (device) pcm frames)
  pcm)

;; Measure the left channel after the gain ramp and limiter lookahead.
(define (loudness pcm)
  (define tail (min (bytes-length pcm) (* 256 4)))
  (/ (for/sum ([i (in-range (- (bytes-length pcm) tail) (bytes-length pcm) 4)])
       (abs (integer-bytes->integer pcm #t (system-big-endian?) i (+ i 2))))
     (/ tail 4)))
