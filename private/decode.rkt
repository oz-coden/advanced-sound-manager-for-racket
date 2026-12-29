#lang racket/base

(require ffi/unsafe
         ffi/unsafe/define
         "library.rkt")

(provide (struct-out clip) decode-file)

(struct clip (pcm channels rate))

(define sndfile
  (load-library '("libsndfile-1.dll" "sndfile.dll")
                '("libsndfile/lib/libsndfile.1.dylib")
                '("libsndfile.so.1" "libsndfile.1.dylib")))

(define-ffi-definer define-sf sndfile #:default-make-fail make-not-available)
(define-cstruct _sf-info ([frames _int64] [rate _int] [channels _int]
                          [format _int] [sections _int] [seekable _int]))
(define-sf sf_open (_fun _path _int _sf-info-pointer -> _pointer))
(define-sf sf_wchar_open (_fun _string/utf-16 _int _sf-info-pointer -> _pointer))
(define-sf sf_readf_short (_fun _pointer _bytes _int64 -> _int64))
(define-sf sf_strerror (_fun _pointer -> _string/utf-8))
(define-sf sf_close (_fun _pointer -> _int))

(define SFM_READ #x10)
;; Bound allocations from file headers, including files reporting unknown length.
(define max-pcm-bytes (* 256 1024 1024))

(define (decode-file path)
  (unless (file-exists? path)
    (raise-arguments-error 'make-sound-manager "audio file does not exist" "path" path))
  (unless sndfile
    (error 'make-sound-manager "could not load libsndfile (see README for installation)"))
  (define info (make-sf-info 0 0 0 0 0 0))
  (define handle #f)
  (dynamic-wind
   (lambda ()
     (set! handle
           (if (eq? (system-type) 'windows)
               (sf_wchar_open (path->string path) SFM_READ info)
               (sf_open path SFM_READ info)))
     (unless handle
       (error 'make-sound-manager "cannot decode ~a: ~a" path (sf_strerror #f))))
   (lambda ()
     (define frames (sf-info-frames info))
     (define channels (sf-info-channels info))
     (define rate (sf-info-rate info))
     (unless (and (positive? frames) (positive? rate) (memv channels '(1 2)))
       (error 'make-sound-manager "expected nonempty mono or stereo audio: ~a" path))
     (define size (* 2 frames channels))
     (when (> size max-pcm-bytes)
       (error 'make-sound-manager "decoded audio exceeds 256 MiB: ~a" path))
     (define pcm (make-bytes size))
     (unless (= frames (sf_readf_short handle pcm frames))
       (error 'make-sound-manager "incomplete audio data in ~a: ~a" path (sf_strerror handle)))
     (clip pcm channels rate))
   (lambda () (sf_close handle))))
