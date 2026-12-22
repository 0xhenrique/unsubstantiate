(define-module (unsubstantiate packages xfce)
  #:use-module (guix packages)
  #:use-module (guix download)
  #:use-module (guix gexp)
  #:use-module (guix utils)
  #:use-module (guix build-system gnu)
  #:use-module ((guix licenses) #:prefix license:)
  #:use-module (gnu packages admin)
  #:use-module (gnu packages disk)
  #:use-module (gnu packages glib)
  #:use-module (gnu packages gnome)
  #:use-module (gnu packages gtk)
  #:use-module (gnu packages linux)
  #:use-module (gnu packages pkg-config)
  #:use-module (gnu packages xfce))

(define-public xfce4-sensors-plugin
  (package
    (name "xfce4-sensors-plugin")
    (version "1.4.4")
    (source
     (origin
       (method url-fetch)
       (uri (string-append "https://archive.xfce.org/src/panel-plugins/"
                           name "/" (version-major+minor version) "/"
                           name "-" version ".tar.bz2"))
       (sha256
        (base32 "1diniicb8ynwzadixpln6c4lbm1cjqzwk2nhhkh41pz572kha5kc"))))
    (build-system gnu-build-system)
    (arguments
     (list
      #:configure-flags
      #~(list (string-append "--with-pathhddtemp="
                             #$(this-package-input "hddtemp")
                             "/sbin/hddtemp")
              (string-append "--with-pathnetcat="
                             #$(this-package-input "netcat")
                             "/bin/netcat")
              ;; The check queries a running hddtemp daemon.
              "--disable-pathchecks")))
    (native-inputs (list intltool pkg-config))
    (inputs
     (list gtk+
           hddtemp
           libnotify
           libxfce4ui
           libxfce4util
           `(,lm-sensors "lib")
           netcat
           xfce4-panel))
    (home-page "https://docs.xfce.org/panel-plugins/xfce4-sensors-plugin")
    (synopsis "Sensor plugin for the Xfce panel")
    (description
     "This plugin for the Xfce panel displays readings from hardware sensors,
including CPU temperature, fan speeds and voltages.  It supports lm-sensors
and hddtemp.")
    (license license:gpl2+)))
