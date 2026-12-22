(define-module (unsubstantiate packages fvwm)
  #:use-module (guix packages)
  #:use-module (guix download)
  #:use-module (guix gexp)
  #:use-module (guix build-system gnu)
  #:use-module ((guix licenses) #:prefix license:)
  #:use-module (gnu packages bash)
  #:use-module (gnu packages freedesktop)
  #:use-module (gnu packages fribidi)
  #:use-module (gnu packages gnome)
  #:use-module (gnu packages image)
  #:use-module (gnu packages perl)
  #:use-module (gnu packages pkg-config)
  #:use-module (gnu packages python)
  #:use-module (gnu packages readline)
  #:use-module (gnu packages xml)
  #:use-module (gnu packages xorg))

(define-public fvwm
  (package
    (name "fvwm")
    (version "2.7.0")
    (source
     (origin
       (method url-fetch)
       (uri (string-append "https://github.com/fvwmorg/fvwm/releases/download/"
                           version "/fvwm-" version ".tar.gz"))
       (sha256
        (base32 "12s1wgkvrvl8m62gpb2918izfx9ysj7hgn9p00blfi3p1gb6v0k6"))))
    (build-system gnu-build-system)
    (arguments
     (list
      ;; configure compiles deliberately sloppy C, which GCC 14 rejects.
      #:configure-flags #~(list "CFLAGS=-g -O2 -fpermissive")
      #:phases
      #~(modify-phases %standard-phases
          (add-after 'unpack 'fix-missing-system-menus
            (lambda _
              ;; Do not crash when /etc/xdg/menus does not exist.
              (substitute* "bin/fvwm-menu-desktop.in"
                (("^    if not found_menus == 0:" all)
                 (string-append "    menudict.setdefault('/etc/xdg/menus', set())\n"
                                all)))))
          (add-after 'install 'install-xsession
            (lambda _
              (let ((xsessions (string-append #$output "/share/xsessions")))
                (mkdir-p xsessions)
                (make-desktop-entry-file
                 (string-append xsessions "/fvwm2.desktop")
                 #:name "FVWM"
                 #:exec (string-append #$output "/bin/fvwm")
                 #:comment '("FVWM")))))
          (add-after 'install 'wrap-python-scripts
            (lambda _
              (wrap-program (string-append #$output "/bin/fvwm-menu-desktop")
                `("GUIX_PYTHONPATH" prefix
                  (,(getenv "GUIX_PYTHONPATH")))))))))
    (native-inputs (list libxslt perl pkg-config))
    (inputs
     (list bash-minimal
           fribidi
           libpng
           (librsvg-for-system)
           libxcursor
           libxext
           libxft
           libxinerama
           libxpm
           libxt
           perl
           python
           python-pyxdg
           readline))
    (home-page "https://www.fvwm.org/")
    (synopsis "Virtual window manager for X11")
    (description
     "FVWM is an extremely powerful ICCCM-compliant multiple virtual desktop
window manager for the X Window system.")
    (license license:gpl2+)))
