(define-module (unsubstantiate packages shells)
  #:use-module (guix packages)
  #:use-module (guix gexp)
  #:use-module (guix git-download)
  #:use-module (guix build-system gnu)
  #:use-module ((guix licenses) #:prefix license:))

(define-public ksh93
  (package
    (name "ksh93")
    (version "1.0.10")
    (source
     (origin
       (method git-fetch)
       (uri (git-reference
             (url "https://github.com/ksh93/ksh")
             (commit (string-append "v" version))))
       (file-name (git-file-name name version))
       (sha256
        (base32 "05vgl2qgclq1gx8fwr5qv6vjniq0qx6z16d8101gvslhybwdddc6"))))
    (build-system gnu-build-system)
    (arguments
     (list
      #:phases
      #~(modify-phases %standard-phases
          (add-after 'unpack 'fix-test-path
            (lambda _
              ;; The test suite resets PATH to /bin:/usr/bin.
              (substitute* "src/cmd/ksh93/tests/shtests"
                (("getconf PATH 2>/dev/null")
                 "print -r -- \"$userPATH\""))))
          (replace 'configure
            (lambda _
              (setenv "HOME" (getcwd))
              (setenv "CCFLAGS" "-O2")
              (setenv "LDFLAGS"
                      (string-append "-Wl,-rpath=" #$output "/lib"))))
          (replace 'build
            (lambda _
              (invoke "sh" "bin/package" "make")))
          (replace 'check
            (lambda* (#:key tests? #:allow-other-keys)
              (when tests?
                (invoke "sh" "bin/shtests" "-p"
                        "alias" "arith" "arrays" "attributes" "bracket"
                        "case" "functions" "glob" "heredoc" "loop" "math"
                        "nameref" "quoting" "return" "substring" "types"))))
          (replace 'install
            (lambda _
              (invoke "sh" "bin/package" "install" #$output))))))
    (home-page "https://github.com/ksh93/ksh")
    (synopsis "KornShell 93u+m")
    (description
     "KSH 93u+m is a maintained continuation of AT&T's KornShell 93, a
command and scripting language that is a superset of the POSIX shell, with
floating-point arithmetic, associative arrays and compound variables.")
    (license license:epl2.0)))
