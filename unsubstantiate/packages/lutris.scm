(define-module (unsubstantiate packages lutris)
  #:use-module (guix packages)
  #:use-module (guix gexp)
  #:use-module (guix git-download)
  #:use-module (guix utils)
  #:use-module (guix build-system meson)
  #:use-module ((guix licenses) #:prefix license:)
  #:use-module (gnu packages bash)
  #:use-module (gnu packages compression)
  #:use-module (gnu packages curl)
  #:use-module (gnu packages file)
  #:use-module (gnu packages freedesktop)
  #:use-module (gnu packages gettext)
  #:use-module (gnu packages gl)
  #:use-module (gnu packages glib)
  #:use-module (gnu packages gnome)
  #:use-module (gnu packages gstreamer)
  #:use-module (gnu packages gtk)
  #:use-module (gnu packages linux)
  #:use-module (gnu packages messaging)
  #:use-module (gnu packages pciutils)
  #:use-module (gnu packages pkg-config)
  #:use-module (gnu packages protobuf)
  #:use-module (gnu packages python)
  #:use-module (gnu packages python-crypto)
  #:use-module (gnu packages python-web)
  #:use-module (gnu packages python-xyz)
  #:use-module (gnu packages vulkan)
  #:use-module (gnu packages webkit)
  #:use-module (gnu packages xml)
  #:use-module (gnu packages xorg))

(define-public lutris
  (package
    (name "lutris")
    (version "0.5.19")
    (source
     (origin
       (method git-fetch)
       (uri (git-reference
             (url "https://github.com/lutris/lutris")
             (commit (string-append "v" version))))
       (file-name (git-file-name name version))
       (sha256
        (base32 "1r460ywinwl317hja71sldj7jnc031wplg0k9l447svy3sgwl188"))))
    (build-system meson-build-system)
    (arguments
     (list
      #:glib-or-gtk? #t
      #:phases
      #~(modify-phases %standard-phases
          (add-after 'unpack 'patch-libmagic
            (lambda* (#:key inputs #:allow-other-keys)
              (substitute* "lutris/util/magic.py"
                (("ctypes\\.util\\.find_library\\(\"magic\"\\)")
                 (string-append "\"" (search-input-file
                                      inputs "/lib/libmagic.so.1")
                                "\"")))))
          (add-after 'unpack 'disable-post-install-script
            (lambda _
              ;; Guix profile hooks update the desktop and icon caches.
              (substitute* "meson.build"
                (("meson\\.add_install_script.*") ""))))
          (add-after 'install 'wrap-lutris
            (lambda* (#:key inputs outputs #:allow-other-keys)
              (wrap-program (string-append #$output "/bin/lutris")
                `("GUIX_PYTHONPATH" prefix
                  (,(getenv "GUIX_PYTHONPATH")
                   ,(string-append #$output "/lib/python"
                                   #$(version-major+minor
                                      (package-version python))
                                   "/site-packages")))
                `("GI_TYPELIB_PATH" prefix (,(getenv "GI_TYPELIB_PATH")))
                `("GST_PLUGIN_SYSTEM_PATH" prefix
                  (,(getenv "GST_PLUGIN_SYSTEM_PATH")))
                `("PATH" suffix
                  ,(map (lambda (program)
                          (dirname (search-input-file inputs program)))
                        '("/bin/7z" "/bin/cabextract" "/bin/curl"
                          "/bin/fuser" "/bin/glxinfo" "/bin/unzip"
                          "/bin/vulkaninfo" "/bin/xrandr"
                          "/bin/lspci")))))))))
    (native-inputs
     (list desktop-file-utils
           gettext-minimal
           `(,glib "bin")
           gobject-introspection
           pkg-config))
    (inputs
     (list bash-minimal
           cabextract
           curl
           file
           gdk-pixbuf
           glib-networking
           gnome-desktop
           gst-libav
           gst-plugins-bad
           gst-plugins-base
           gst-plugins-good
           gst-plugins-ugly
           gstreamer
           gtk+
           libappindicator
           libnotify
           mesa-utils
           7zip
           pango
           pciutils
           psmisc
           python
           python-certifi
           python-dbus
           python-distro
           python-evdev
           python-lxml
           python-pillow
           python-protobuf
           python-pycairo
           python-pygobject
           python-pypresence
           python-pyyaml
           python-requests
           python-setproctitle
           unzip
           vulkan-tools
           webkitgtk-for-gtk3
           xrandr))
    (home-page "https://lutris.net")
    (synopsis "Open gaming platform for GNU/Linux")
    (description
     "Lutris is an open source gaming platform for GNU/Linux.  It makes gaming
on Linux easier by managing, installing and providing optimal settings for
games.")
    (license license:gpl3+)))
