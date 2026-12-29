#lang racket/base

(require ffi/unsafe)

(provide load-library)

;; Keep require usable for documentation and package setup on machines without
;; the audio libraries. Only the first operation that needs a library fails.
(define (load-library windows formula dylib soname)
  (define candidates
    (case (system-type)
      [(windows) windows]
      [(macosx) (list (build-path "/opt/homebrew/opt" formula "lib" dylib)
                      (build-path "/usr/local/opt" formula "lib" dylib)
                      dylib)]
      [else (list soname)]))
  (for/or ([name (in-list candidates)])
    (ffi-lib name #:fail (lambda () #f))))
