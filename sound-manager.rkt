#lang racket

(define-values (backend-open backend-play backend-update-loop backend-stop backend-status)
  (case (system-type)
    [(windows)
     (values (dynamic-require "sound-win.rkt" 'mci-open)
             (dynamic-require "sound-win.rkt" 'mci-play)
             (dynamic-require "sound-win.rkt" 'mci-update-loop)
             (dynamic-require "sound-win.rkt" 'mci-stop)
             (dynamic-require "sound-win.rkt" 'mci-status))]
    
    [(macosx unix)
     (let ([dummy-action (lambda args (void))]
           [dummy-status (lambda args "stopped")])
       (values dummy-action dummy-action dummy-action dummy-action dummy-status))]
    
    [else
     (error "Unsupported OS")]))

(define (make-sound-manager path [async? #t] [loop? #f])
  (define id (gensym 'sound))
  
  (backend-open path id)
    
  (define (play-sound-manager)
    (backend-play id loop?)
    (unless async?
      (let loop-wait ()
        (when (equal? (backend-status id) "playing")
          (sleep 0.1)
          (loop-wait))))
    #t)
    
  (define (stop-sound-manager)
    (backend-stop id)
    #t)
    
  (define (loop-sound-manager new-loop?)
    (if (boolean? new-loop?) 
        (begin
          (set! loop? new-loop?)
          (when (equal? (backend-status id) "playing")
            (backend-update-loop id loop?))
          #t)
        (error "loop-sound-manager, Incorrect value: " new-loop?)))
        
  (define (get-sound-loop?) loop?)
  
  (define (dispatch function)
    (match function
      ['play-sound-manager play-sound-manager]
      ['stop-sound-manager stop-sound-manager]
      ['loop-sound-manager loop-sound-manager]
      ['get-sound-loop? get-sound-loop?]
      [else (error "sound-manager dispatch, No function available: " function)]))
  dispatch)

(define (play-sound-manager manager) ((manager 'play-sound-manager)))
(define (stop-sound-manager manager) ((manager 'stop-sound-manager)))
(define (loop-sound-manager manager loop?) ((manager 'loop-sound-manager) loop?))
(define (get-sound-loop? manager) ((manager 'get-sound-loop?)))

(provide make-sound-manager)
(provide play-sound-manager stop-sound-manager loop-sound-manager get-sound-loop?)