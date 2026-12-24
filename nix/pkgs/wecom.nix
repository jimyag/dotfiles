{
  fetchurl,
  runCommand,
  dpkg,
  buildFHSEnv,
  glibcLocales,
  makeDesktopItem,
}:

let
  version = "5.0.13.8035-12";
  src = fetchurl {
    url = "https://github.com/pujx233/wecom-linux/releases/download/v${version}/com.qq.wecom.spark_${version}_amd64.deb";
    sha256 = "e6d61d0a109253a03ac2a3d1ba96c8fd5446e20d0bb50523e85b0213e2724b69";
  };
  bundle =
    runCommand "wecom-community-${version}"
      {
        nativeBuildInputs = [ dpkg ];
      }
      ''
        dpkg-deb -x ${src} unpacked
        mv unpacked/opt/apps/com.qq.wecom.spark/files "$out"
        cp unpacked/usr/share/icons/hicolor/scalable/apps/com.qq.wecom.spark.svg "$out/wecom.svg"
        # Keep the previous Wine prefix intact and make the copied Nix store template writable.
        substituteInPlace "$out/start.sh" \
          --replace-fail '/wecom"' '/wecom-community"' \
          --replace-fail 'rm -rf -- "$temporary/prefix/wecom-compat"' \
                         'chmod -R u+w "$temporary/prefix"; rm -rf -- "$temporary/prefix/wecom-compat"'
      '';
  desktop = makeDesktopItem {
    name = "wecom";
    desktopName = "企业微信";
    genericName = "WeCom";
    exec = "wecom";
    icon = "${bundle}/wecom.svg";
    startupWMClass = "wxwork.exe";
    categories = [
      "Network"
      "InstantMessaging"
    ];
  };
in
buildFHSEnv {
  name = "wecom";
  multiPkgs = null;
  targetPkgs =
    p: with p; [
      bash
      coreutils
      util-linux
      file
      xdg-utils
      glib
      dbus
      cacert
      (python3.withPackages (ps: [ ps.pygobject3 ]))
      stdenv.cc.cc.lib
      libX11
      libXext
      libXrandr
      libXrender
      libXcursor
      libXi
      libXfixes
      libXcomposite
      libXinerama
      libxkbcommon
      libxcb
      libXdamage
      libXxf86vm
      freetype
      fontconfig
      gnutls
      libpulseaudio
      alsa-lib
      libGL
      vulkan-loader
      udev
      libusb1
      v4l-utils
      cups
      krb5
      pipewire
      ffmpeg
      gst_all_1.gstreamer
      gst_all_1.gst-plugins-base
      gst_all_1.gst-plugins-good
      gst_all_1.gst-libav
    ];
  profile = ''
    umask 077
    export LOCALE_ARCHIVE=${glibcLocales}/lib/locale/locale-archive
  '';
  runScript = "${bundle}/start.sh";
  extraInstallCommands = ''
    mkdir -p "$out/share/applications"
    ln -s ${desktop}/share/applications/wecom.desktop "$out/share/applications/"
  '';
}
