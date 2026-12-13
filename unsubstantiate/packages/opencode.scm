(define-module (unsubstantiate packages opencode)
  #:use-module (guix packages)
  #:use-module (guix download)
  #:use-module (guix gexp)
  #:use-module (guix utils)
  #:use-module (guix build-system copy)
  #:use-module ((guix licenses) #:prefix license:)
  #:use-module (gnu packages bash)
  #:use-module (gnu packages bootstrap)
  #:use-module (gnu packages elf)
  #:use-module (gnu packages freedesktop)
  #:use-module (gnu packages gcc)
  #:use-module (gnu packages linux)
  #:use-module (gnu packages pulseaudio)
  #:use-module (gnu packages rust-apps)
  #:use-module (gnu packages xorg)
  #:use-module (nonguix build-system chromium-binary)
  #:use-module (ice-9 match))

(define (opencode-release-uri version file)
  (string-append "https://github.com/anomalyco/opencode/releases/download/v"
                 version "/" file))

(define-public opencode
  (package
    (name "opencode")
    (version "2.5.1")
    (source
     (match (%current-system)
       ("aarch64-linux"
        (origin
          (method url-fetch)
          (uri (opencode-release-uri version "opencode-linux-arm64.tar.gz"))
          (file-name (string-append name "-" version "-aarch64.tar.gz"))
          (sha256
           (base32 "0wiky92qhfry2b1rj3c4yh8lygf5mqwf68i610c1af1766aipz3a"))))
       (_
        (origin
          (method url-fetch)
          (uri (opencode-release-uri version "opencode-linux-x64.tar.gz"))
          (file-name (string-append name "-" version "-x86_64.tar.gz"))
          (sha256
           (base32 "1vqx55j7p1kgp29d7bxgd57h8lk907ybbxd18bm9h731vsrrzys4"))))))
    (build-system copy-build-system)
    (supported-systems '("x86_64-linux" "aarch64-linux"))
    (arguments
     (list
      #:strip-binaries? #f
      #:validate-runpath? #f
      #:install-plan #~'(("opencode" "bin/"))
      #:imported-modules `((guix elf) ,@%copy-build-system-modules)
      #:modules '((guix build copy-build-system)
                  (guix build utils)
                  (guix elf)
                  (ice-9 binary-ports)
                  (rnrs bytevectors)
                  (srfi srfi-1))
      #:phases
      #~(modify-phases %standard-phases
          (replace 'unpack
            (lambda* (#:key source #:allow-other-keys)
              (invoke "tar" "xzf" source)))
          (add-after 'unpack 'patch-elf
            (lambda* (#:key inputs #:allow-other-keys)
              (let ((rpath
                     (delete-duplicates
                      (map (lambda (lib)
                             (dirname (search-input-file
                                       inputs (string-append "lib/" lib))))
                           '("libc.so.6" "libstdc++.so.6" "libgcc_s.so.1"
                             "libwayland-client.so.0" "libxcb.so.1"
                             "libasound.so.2" "libpulse.so.0")))))
                (invoke "patchelf"
                        "--set-interpreter"
                        (search-input-file inputs #$(glibc-dynamic-linker))
                        "--force-rpath"
                        "--set-rpath" (string-join rpath ":")
                        "opencode"))))
          (add-after 'patch-elf 'fix-verdef
            (lambda _
              (let* ((file "opencode")
                     (bv (call-with-input-file file get-bytevector-all
                           #:binary #t))
                     (elf (parse-elf bv))
                     (order (elf-byte-order elf))
                     (dynamic (elf-section-by-name elf ".dynamic"))
                     (verdef (elf-section-by-name elf ".gnu.version_d"))
                     (start (elf-section-offset dynamic))
                     (end (+ start (elf-section-size dynamic))))
                (let loop ((offset start))
                  (when (< offset end)
                    (let ((tag (bytevector-u64-ref bv offset order)))
                      (cond
                       ((= tag #x6ffffffc)       ;DT_VERDEF
                        (let ((value (make-bytevector 8))
                              (port (open-file file "r+b")))
                          (bytevector-u64-set! value 0
                                               (elf-section-addr verdef)
                                               order)
                          (seek port (+ offset 8) SEEK_SET)
                          (put-bytevector port value)
                          (close-port port)))
                       ((zero? tag) #t)          ;DT_NULL
                       (else (loop (+ offset 16))))))))))
          (add-after 'install 'wrap
            (lambda* (#:key inputs #:allow-other-keys)
              (wrap-program (string-append #$output "/bin/opencode")
                '("OPENCODE_DISABLE_AUTOUPDATE" = ("true"))
                `("PATH" suffix
                  (,(dirname (search-input-file inputs "bin/rg")))))))
          (add-after 'wrap 'install-completions
            (lambda _
              (let ((exe (string-append #$output "/bin/opencode"))
                    (share (string-append #$output "/share")))
                (for-each (lambda (var)
                            (let ((dir (string-append (getcwd) "/scratch/"
                                                      var)))
                              (mkdir-p dir)
                              (setenv var dir)))
                          '("HOME" "TMPDIR" "XDG_CONFIG_HOME" "XDG_DATA_HOME"
                            "XDG_STATE_HOME" "XDG_CACHE_HOME"))
                (for-each
                 (lambda (spec)
                   (let ((shell (car spec))
                         (file (string-append share "/" (cadr spec))))
                     (mkdir-p (dirname file))
                     (invoke "sh" "-c"
                             (string-append exe " --completions " shell
                                            " > " file))))
                 '(("bash" "bash-completion/completions/opencode")
                   ("zsh" "zsh/site-functions/_opencode")
                   ("fish" "fish/vendor_completions.d/opencode.fish")))))))))
    (native-inputs (list patchelf-0.16))
    (inputs
     (list alsa-lib
           bash-minimal
           `(,gcc "lib")
           libxcb
           pulseaudio
           ripgrep
           wayland))
    (home-page "https://opencode.ai")
    (synopsis "AI coding agent for the terminal")
    (description
     "OpenCode is an open source AI coding agent.  It provides a terminal user
interface, a non-interactive @command{opencode run} mode and a client/server
architecture, and works with many large language model providers.")
    (license license:expat)))

(define-public opencode-desktop
  (package
    (name "opencode-desktop")
    (version (package-version opencode))
    (source
     (match (%current-system)
       ("aarch64-linux"
        (origin
          (method url-fetch)
          (uri (opencode-release-uri version
                                     "opencode-desktop-linux-arm64.deb"))
          (sha256
           (base32 "0v070cyyq8id46yvxl2g2wnfil7g5rncykb118qi37lmzb51f2r8"))))
       (_
        (origin
          (method url-fetch)
          (uri (opencode-release-uri version
                                     "opencode-desktop-linux-amd64.deb"))
          (sha256
           (base32 "1wnk4iin7sw2sclqw8vpcl537z5h8b97j5y4vskjiii5vaw7n2ww"))))))
    ;; Bundles Electron 44, newer than what nonguix packages.
    (build-system chromium-binary-build-system)
    (supported-systems '("x86_64-linux" "aarch64-linux"))
    (arguments
     (list
      #:validate-runpath? #f   ;bundled Electron libraries and Node addons
      #:wrapper-plan
      #~'(("lib/OpenCode/ai.opencode" (("out" "/lib/OpenCode")))
          "lib/OpenCode/chrome_crashpad_handler")
      #:phases
      #~(modify-phases %standard-phases
          (add-after 'binary-unpack 'setup-cwd
            (lambda _
              (copy-recursively "usr/" ".")
              (rename-file "opt/" "lib")
              (for-each delete-file-recursively
                        (filter file-exists?
                                '("usr" "control.tar.xz" "control.tar.gz"
                                  "share/doc")))
              (delete-file "lib/OpenCode/chrome-sandbox")
              (delete-file "lib/OpenCode/resources/apparmor-profile")
              (substitute* (find-files "share/applications" "\\.desktop$")
                (("/opt/OpenCode/ai\\.opencode")
                 (string-append #$output "/bin/opencode-desktop")))))
          (add-after 'install 'symlink-binary-file
            (lambda _
              (mkdir-p (string-append #$output "/bin"))
              (symlink (string-append #$output "/lib/OpenCode/ai.opencode")
                       (string-append #$output "/bin/opencode-desktop"))))
          (add-after 'install 'use-guix-opencode
            (lambda* (#:key inputs #:allow-other-keys)
              (let ((cli (string-append #$output
                                        "/lib/OpenCode/resources/opencode-cli")))
                (delete-file cli)
                (call-with-output-file cli
                  (lambda (port)
                    (format port "#!~a~%unset LD_LIBRARY_PATH~%exec ~a \"$@\"~%"
                            (search-input-file inputs "bin/bash")
                            (search-input-file inputs "bin/opencode"))))
                (chmod cli #o555)))))))
    (inputs (list opencode))
    (home-page "https://opencode.ai")
    (synopsis "Desktop client for the OpenCode AI coding agent")
    (description
     "OpenCode Desktop is an Electron graphical client for OpenCode, the open
source AI coding agent.  It runs the @command{opencode} command-line program
as its backend server.")
    (license license:expat)))
