#lang racket/base

(require ffi/unsafe)

(provide load-library)

;; Keep require usable for documentation and package setup on machines without
;; the audio libraries. Only the first operation that needs a library fails.
(define (load-library windows mac unix)
  (define candidates
    (case (system-type)
      [(windows) windows]
      [(macosx) (for*/list ([dir '("/opt/homebrew/opt/" "/usr/local/opt/")]
                            [file (in-list mac)])
                  (string-append dir file))]
      [else unix]))
  (for/or ([name (in-list (if (eq? (system-type) 'macosx)
                              (append candidates unix)
                              candidates))])
    (ffi-lib name #:fail (lambda () #f))))
