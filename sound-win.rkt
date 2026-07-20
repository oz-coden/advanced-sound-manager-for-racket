#lang racket

(require ffi/unsafe
         ffi/unsafe/define
         ffi/unsafe/custodian
         ffi/unsafe/atomic)

(define winmm-lib (ffi-lib "winmm.dll"))
(define-ffi-definer define-winmm winmm-lib)

(define BUFFER-SIZE 512)
(define BUFFER-BYTES-SIZE (* 2 BUFFER-SIZE))

(define-winmm mciGetErrorStringW
  (_fun _int
        [buf : _pointer = (malloc BUFFER-BYTES-SIZE)]
        [_int = BUFFER-SIZE]
        -> [ret : _bool]
        -> (and ret (cast buf _pointer _string/utf-16))))

(define-winmm mciSendStringW
  (_fun _string/utf-16 [_pointer = #f] [_int = 0] [_pointer = #f]
        -> [ret : _int]
        -> (if (zero? ret)
               (void)
               (error 'mciSendStringW "~a" (mciGetErrorStringW ret)))))

(define (mci-send fmt . args)
  (mciSendStringW (apply format fmt args)))

(define-winmm mciSendStringW*
  (_fun _string/utf-16
        [buf : _pointer = (malloc BUFFER-BYTES-SIZE)]
        [_int = BUFFER-SIZE]
        [_pointer = #f]
        -> [ret : _int]
        -> (if (zero? ret)
               (cast buf _pointer _string/utf-16)
               (error 'mciSendStringW* "~a" (mciGetErrorStringW ret))))
  #:c-id mciSendStringW)

(define (mci-send* fmt . args)
  (mciSendStringW* (apply format fmt args)))

(define (mci-open file id)
  (call-as-atomic
   (lambda ()
     (mci-send "open \"~a\" type mpegvideo alias ~a" (simplify-path file) id)
     
     (define (cleanup)
       (with-handlers ([exn:fail? (lambda (e) (void))])
         (mci-send "stop ~a" id)
         (mci-send "close ~a" id)))
     
     (register-custodian-shutdown
      id
      (lambda (id) (cleanup))
      (current-custodian))
      
     (plumber-add-flush! 
      (current-plumber)
      (lambda (handle) (cleanup))))))

(define (mci-play id loop?)
  (if loop?
      (mci-send "play ~a from 0 repeat" id)
      (mci-send "play ~a from 0" id)))

(define (mci-update-loop id loop?)
  (if loop?
      (mci-send "play ~a repeat" id)
      (mci-send "play ~a" id)))

(define (mci-stop id)
  (with-handlers ([exn:fail? (lambda (e) (void))])
    (mci-send "stop ~a" id)))

(define (mci-status id)
  (with-handlers ([exn:fail? (lambda (e) "unknown")])
    (mci-send* "status ~a mode" id)))

(define (get-sound-length id)
  (with-handlers ([exn:fail? (lambda (e) 0)])
    (string->number (mci-send* "status ~a length" id))))

(provide mci-open mci-play mci-update-loop mci-stop mci-status get-sound-length)