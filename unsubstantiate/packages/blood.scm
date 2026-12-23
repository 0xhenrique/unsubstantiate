(define-module (unsubstantiate packages blood)
  #:use-module (guix packages)
  #:use-module (guix download)
  #:use-module (guix gexp)
  #:use-module (guix git-download)
  #:use-module (guix utils)
  #:use-module (guix build-system gnu)
  #:use-module ((guix licenses) #:prefix license:)
  #:use-module (gnu packages base)
  #:use-module (gnu packages bash)
  #:use-module (gnu packages bootstrap)
  #:use-module (gnu packages elf)
  #:use-module (gnu packages llvm))

(define blood-seed
  (origin
    (method url-fetch)
    (uri (string-append "https://github.com/anomalyco/blood/releases/download/"
                        "v0.0.19/blood-0.0.19-linux-x86_64.tar.gz"))
    (sha256
     (base32 "1j5rl641zh0cscqi45f19p3nzj2x9snd430sj02dx9965yic3n8y"))))

(define-public blood
  (package
    (name "blood")
    (version "0.0.19")
    (source
     (origin
       (method git-fetch)
       (uri (git-reference
             (url "https://github.com/anomalyco/blood")
             (commit (string-append "v" version))))
       (file-name (git-file-name name version))
       (sha256
        (base32 "08fyyqbwkna5a8ha6xjz7qz77raysh6dc0lf7pzp7q6gflfjhjby"))))
    (build-system gnu-build-system)
    ;; The seed needs an x86-64-v3 CPU (Intel Haswell, AMD Zen or newer).
    (supported-systems '("x86_64-linux"))
    (arguments
     (list
      ;; std-store is sealed against the exact bytes of the compiler, so
      ;; nothing may touch either of them after the build phase. That includes
      ;; grafts: if Guix ever grafts glibc, blood will report that std-store
      ;; "does not match this compiler" until it is built with --no-grafts.
      #:strip-binaries? #f
      ;; The sealed libblood_rt_dev.so lists ld-linux-x86-64.so.2 as a
      ;; dependency without a RUNPATH
      #:validate-runpath? #f
      #:phases
      #~(modify-phases %standard-phases
          (add-after 'unpack 'use-guix-dynamic-linker
            (lambda _
              ;; Needed for the linker in 'blood run' and 'blood test'
              (substitute* "compiler/dev_x64/elf_dyn.blood"
                (("return \\.Some\\(\"/lib64/ld-linux-x86-64\\.so\\.2\"\\)")
                 (string-append "return .Some(\"" #$glibc
                                #$(glibc-dynamic-linker "x86_64-linux")
                                "\")")))))
          (add-after 'unpack 'unpack-seed
            (lambda _
              (mkdir-p "../seed")
              (invoke "tar" "xf" #+blood-seed "-C" "../seed")
              (invoke "patchelf" "--set-interpreter"
                      (string-append #$glibc
                                     #$(glibc-dynamic-linker "x86_64-linux"))
                      "../seed/blood")))
          (delete 'configure)
          (replace 'build
            (lambda* (#:key parallel-build? #:allow-other-keys)
              (let* ((top (dirname (getcwd)))
                     (root (getcwd))
                     (seed (string-append top "/seed"))
                     (compiler-tree (string-append top "/compiler-tree"))
                     (dev-tree (string-append top "/dev-tree"))
                     (dist (string-append #$output "/lib/blood"))
                     (blood (string-append dist "/blood"))
                     (blood-dev (string-append dist "/blood-dev")))
                (for-each (lambda (setting)
                            (setenv (car setting) (cdr setting)))
                          `(("HOME" . ,top)
                            ("BLOOD_CALLS" . "off")
                            ("BLOOD_CPU" . "x86-64-v3")
                            ;; More jobs mostly cost memory.
                            ("BLOOD_JOBS"
                             . ,(number->string
                                 (if parallel-build?
                                     (min 8 (parallel-job-count))
                                     1)))
                            ("BLOOD_OBJ_CACHE" . "0")
                            ("BLOOD_STD_STORE" . "0")
                            ("BLOOD_TOOLCHAIN" . "local")))
                (mkdir-p dist)

                (invoke "sh" "tools/stage-bootstrap-ws.sh" compiler-tree)
                (with-directory-excursion compiler-tree
                  (invoke (string-append seed "/blood")
                          "--db" (string-append top "/compiler-db")
                          "build" "blood.drive.main" "-o" blood)
                  (invoke "strip" "--strip-all" blood)
                  (invoke blood "build" "--std-store"
                          (string-append dist "/std-store")))

                (for-each (lambda (directory)
                            (copy-recursively
                             (string-append root "/" directory)
                             (string-append dev-tree "/" directory)))
                          '("std" "pkg/binfmt" "pkg/tar" "apps/bdev"))
                (with-directory-excursion dev-tree
                  (call-with-output-file "workspace.blood"
                    (lambda (port)
                      (display "Workspace { members: [\"std\", \
\"pkg/binfmt\", \"pkg/tar\", \"apps/bdev\"] }\n" port)))
                  (invoke blood "--db" (string-append top "/dev-db")
                          "build" "bdev.main" "-o" blood-dev)
                  (invoke "strip" "--strip-all" blood-dev))

                ;; skills, API signatures, migration notes and whatnot
                (copy-recursively (string-append seed "/share")
                                  (string-append dist "/share")))))
          (delete 'check)
          (replace 'install
            (lambda _
              (for-each
               (lambda (program)
                 (let ((wrapper (string-append #$output "/bin/" program)))
                   (mkdir-p (dirname wrapper))
                   (call-with-output-file wrapper
                     (lambda (port)
                       (format port "#!~a
export PATH=\"~a${PATH:+:$PATH}\"
export LIBRARY_PATH=\"~a${LIBRARY_PATH:+:$LIBRARY_PATH}\"
# Downloaded toolchains expect a non-Guix system.
export BLOOD_TOOLCHAIN_AUTO=\"${BLOOD_TOOLCHAIN_AUTO-0}\"
exec -a \"$0\" ~a \"$@\"
"
                               #$(file-append bash-minimal "/bin/bash")
                               (string-join
                                '#$(list (file-append clang-toolchain-22 "/bin")
                                         (file-append lld-wrapper "/bin")
                                         (file-append lld-22 "/bin"))
                                ":")
                               #$(file-append clang-toolchain-22 "/lib")
                               (string-append #$output "/lib/blood/"
                                              program))))
                   (chmod wrapper #o555)))
               '("blood" "blood-dev"))
              (let ((doc (string-append #$output "/share/doc/"
                                        #$name "-" #$version)))
                (for-each (lambda (file) (install-file file doc))
                          '("README.md" "THIRD-PARTY-NOTICES.md"
                            "UNICODE-LICENSE.txt")))))
          (add-after 'install 'check-installed
            (lambda* (#:key tests? #:allow-other-keys)
              (when tests?
                (let ((blood (string-append #$output "/bin/blood"))
                      (scratch (string-append (dirname (getcwd)) "/scratch")))
                  (for-each unsetenv
                            '("BLOOD_STD_STORE" "BLOOD_OBJ_CACHE"
                              "BLOOD_TOOLCHAIN" "LIBRARY_PATH"))
                  (invoke "sh" "tools/check-packaged-std.sh" blood)
                  (mkdir-p scratch)
                  (with-directory-excursion scratch
                    (invoke blood "new" "hello")
                    (with-directory-excursion "hello"
                      (invoke blood "test")
                      (invoke blood "run")
                      (invoke blood "build" "hello.main" "-o" "hello")
                      (invoke "./hello"))))))))))
    (native-inputs (list patchelf))
    (inputs (list bash-minimal clang-toolchain-22 glibc lld-22 lld-wrapper))
    (home-page "https://blood-lang.org")
    (synopsis "Compiler and tools for the Blood systems language")
    (description
     "Blood is a systems programming language that compiles to native code and
WebAssembly. It checks ownership at compile time, without a garbage collector
or lifetime annotations, and functions declare the services they use so that
tests can replace them. The @command{blood} command checks, tests, builds,
runs, lints and profiles Blood code.")
    ;; The Unicode data tables in std are under the Unicode license.
    (license (list license:expat license:unicode))))
