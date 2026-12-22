(define-module (unsubstantiate packages nscde)
  #:use-module (guix packages)
  #:use-module (guix download)
  #:use-module (guix gexp)
  #:use-module (guix build-system gnu)
  #:use-module ((guix licenses) #:prefix license:)
  #:use-module (gnu packages bash)
  #:use-module (gnu packages compton)
  #:use-module (gnu packages fonts)
  #:use-module (gnu packages freedesktop)
  #:use-module (gnu packages gettext)
  #:use-module (gnu packages gnome)
  #:use-module (gnu packages imagemagick)
  #:use-module (gnu packages linux)
  #:use-module (gnu packages monitoring)
  #:use-module (gnu packages pkg-config)
  #:use-module (gnu packages python)
  #:use-module (gnu packages python-xyz)
  #:use-module (gnu packages qt)
  #:use-module (gnu packages window-management)
  #:use-module (gnu packages xdisorg)
  #:use-module (gnu packages xorg)
  #:use-module (unsubstantiate packages fvwm)
  #:use-module (unsubstantiate packages shells))

(define-public nscde
  (package
    (name "nscde")
    (version "2.3")
    (source
     (origin
       (method url-fetch)
       (uri (string-append "https://github.com/NsCDE/NsCDE/releases/download/"
                           version "/NsCDE-" version ".tar.gz"))
       (sha256
        (base32 "1bm607dvqfdc3ir7l1aswfsfyb2la7rgp0g3023b9v2iksaal5mr"))))
    (build-system gnu-build-system)
    (arguments
     (list
      #:tests? #f                       ;no test suite
      #:phases
      #~(modify-phases %standard-phases
          (add-after 'unpack 'patch-paths
            (lambda* (#:key inputs #:allow-other-keys)
              ;; Guix's xrdb already defaults to a working cpp.
              (substitute* '("bin/nscde.in"
                             "data/fvwm/Functions.fvwmconf.in"
                             "lib/scripts/ColorMgr.in"
                             "nscde_tools/chtheme.in")
                (("xrdb -cpp /usr/bin/cpp") "xrdb")
                (("whence -qp xrdb cpp") "whence -qp xrdb"))
              ;; On Guix, ksh93's echo does not interpret options.
              (substitute* "configure"
                (("ECHONE=\"echo -ne\"") "ECHONE=\"printf %b\""))
              ;; Upstream quotes the whole pipeline as a single command.
              (substitute* "data/fvwm/Functions.fvwmconf.in"
                (("'@KSH@ -c echo \"Xft.dpi: 96\" \\| xrdb -merge'")
                 "@KSH@ -c 'echo \"Xft.dpi: 96\" | xrdb -merge'"))
              ;; Upstream typo for ksh93.
              (substitute* "lib/scripts/PowerSaveMgr.in"
                (("/usr/bin/env ksh03") "@KSH@"))
              (substitute* "data/config_templates/Dunst.conf.in"
                (("/usr/bin/rofi")
                 (search-input-file inputs "/bin/rofi"))
                (("/usr/bin/xdg-open")
                 (search-input-file inputs "/bin/xdg-open")))))
          (add-after 'install 'wrap-nscde
            (lambda* (#:key inputs #:allow-other-keys)
              ;; Everything else is started from here and inherits this
              ;; environment.  Use a suffix so the user's programs, such as a
              ;; privileged xscreensaver, take precedence.
              (wrap-program (string-append #$output "/bin/nscde")
                `("PATH" suffix
                  ,(map (lambda (program)
                          (dirname (search-input-file
                                    inputs (string-append "/bin/" program))))
                        '("fvwm" "ksh" "python3" "gettext" "convert"
                          "dunst" "gkrellm" "notify-send" "picom" "pkill"
                          "rofi" "stalonetray" "xclip" "xdg-open" "xdotool"
                          "xdpyinfo" "xprop" "xrandr" "xrdb" "xrefresh"
                          "xscreensaver" "xset" "xsettingsd" "xterm"
                          "xwininfo")))
                `("GUIX_PYTHONPATH" prefix
                  (,(getenv "GUIX_PYTHONPATH")))))))))
    (native-inputs (list pkg-config))
    (inputs
     (list bash-minimal
           dunst
           fvwm
           gettext-minimal
           gkrellm
           imagemagick
           ksh93
           libnotify
           libx11
           libxext
           libxpm
           picom
           procps
           python
           python-psutil
           python-pyqt
           python-pyxdg
           python-pyyaml
           rofi
           stalonetray
           xclip
           xdg-utils
           xdotool
           xdpyinfo
           xprop
           xrandr
           xrdb
           xrefresh
           xscreensaver
           xset
           xsettingsd
           xterm
           xwininfo))
    (propagated-inputs (list font-dejavu))
    (home-page "https://github.com/NsCDE/NsCDE")
    (synopsis "Modern and functional CDE desktop based on FVWM")
    (description
     "NsCDE, the Not so Common Desktop Environment, is a retro but powerful
UNIX desktop environment which resembles the look, and partially the feel, of
CDE, with a more flexible framework beneath the surface.  It is a heavyweight
FVWM theme combined with other free software components, custom FVWM
applications and extensive configuration.")
    (license license:gpl3)))
