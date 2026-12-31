{
  lib,
  makeDesktopItem,
  stdenv,
  fetchurl,
  dpkg,
  autoPatchelfHook,
  makeWrapper,
  patchelf,
  bash,
  coreutils,
  file,
  glibcLocales,
  ibus,
  python3,
  util-linux,
  xdg-utils,
  xkeyboard-config,
  alsa-lib,
  cups,
  dbus,
  ffmpeg_8,
  fontconfig,
  freetype,
  glib,
  gnutls,
  gst_all_1,
  krb5,
  libgphoto2,
  libglvnd,
  libpcap,
  libpulseaudio,
  libusb1,
  libv4l,
  libx11,
  libxcb,
  libxcomposite,
  libxcursor,
  libxdamage,
  libxext,
  libxfixes,
  libxi,
  libxinerama,
  libxkbcommon,
  libxrandr,
  libxrender,
  libxxf86vm,
  ocl-icd,
  pcsclite,
  pipewire,
  sane-backends,
  sdl2-compat,
  systemdLibs,
  unixodbc,
  vulkan-loader,
  wayland,
}:
let
  desktop = makeDesktopItem {
    name = "wecom";
    desktopName = "企业微信";
    genericName = "WeCom";
    exec = "wecom";
    icon = "wecom";
    startupWMClass = "wxwork.exe";
    categories = [
      "Network"
      "InstantMessaging"
    ];
  };
  python = python3.withPackages (ps: [ ps.pygobject3 ]);
  wineDlopenPath = lib.makeLibraryPath [
    cups
    dbus
    fontconfig
    freetype
    gnutls
    libglvnd
    libv4l
    libxcomposite
    libxcursor
    libxdamage
    libxfixes
    libxi
    libxinerama
    libxrandr
    libxrender
    libxxf86vm
    sdl2-compat
    unixodbc
    vulkan-loader
  ];
in
stdenv.mkDerivation (finalAttrs: {
  pname = "wecom";
  version = "5.0.13.8035-13";

  src = fetchurl {
    url = "https://github.com/pujx233/wecom-linux/releases/download/v${finalAttrs.version}/com.qq.wecom.spark_${finalAttrs.version}_amd64.deb";
    sha256 = "031208642c6b05acaf3d095e4f32c7db88671e9c77421871ec1ac38d3ae4fc54";
  };

  nativeBuildInputs = [
    dpkg
    autoPatchelfHook
    makeWrapper
    patchelf
  ];

  buildInputs = [
    alsa-lib
    ffmpeg_8
    glib
    gst_all_1.gst-plugins-base
    gst_all_1.gstreamer
    krb5
    libgphoto2
    libpcap
    libpulseaudio
    libusb1
    libxcb
    libxext
    libxkbcommon
    ocl-icd
    pcsclite
    sane-backends
    stdenv.cc.cc.lib
    systemdLibs
    wayland
  ];

  dontConfigure = true;
  dontBuild = true;
  dontStrip = true;
  dontPatchShebangs = true;
  dontPatchELF = true;
  dontAutoPatchelf = true;

  unpackPhase = ''
    runHook preUnpack
    dpkg-deb -x "$src" .
    runHook postUnpack
  '';

  installPhase = ''
    runHook preInstall

    app="$out/lib/wecom"
    mkdir -p "$out/bin" "$out/lib" "$out/share/applications"
    mv opt/apps/com.qq.wecom.spark/files "$app"
    install -Dm644 usr/share/icons/hicolor/scalable/apps/com.qq.wecom.spark.svg "$out/share/icons/hicolor/scalable/apps/wecom.svg"
    scripts="$app/template/wecom-compat/scripts"

    # Keep the earlier Wine prefix untouched.
    substituteInPlace "$app/start.sh" \
      --replace-fail '/wecom"' '/wecom-community"' \
      --replace-fail '#!/usr/bin/env bash' '#!${lib.getExe bash}' \
      --replace-fail '"$root/template/." "$temporary/prefix"' \
        $'"$root/template/." "$temporary/prefix"\n  chmod -R u+w -- "$temporary/prefix"' \
      --replace-fail '--no-preserve=links --remove-destination' '--no-preserve=links,mode --remove-destination'

    # The store normalizes wine.inf's mtime, which Wine uses to detect prefix updates.
    substituteInPlace "$app/start.sh" \
      --replace-fail '  python3 "$root/configure-prefix.py" "$root" "$state/prefix" --idle-checked --stage-settings' "$(cat <<'EOF'
      stamp="$state/prefix/.update-timestamp"
      if [[ -f "$stamp" && "$(<"$stamp")" == "$(<"$root/template/.update-timestamp")" ]]; then
        stat -c %Y -- "$root/wine/share/wine/wine.inf" > "$stamp"
      fi
      python3 "$root/configure-prefix.py" "$root" "$state/prefix" --idle-checked --stage-settings
    EOF
    )"

    substituteInPlace "$app/launch.sh" "$scripts/ibus-xim.py" \
      --replace-fail '/usr/libexec/ibus-x11' '${ibus}/libexec/ibus-x11'
    substituteInPlace "$scripts/ibus-xim.py" "$scripts/screencast.py" "$scripts/launch-wecom.sh" \
      --replace-fail '/usr/bin/python3' '${python}/bin/python3'
    chmod +x "$scripts/screencast.py"
    substituteInPlace "$app/configure-prefix.py" "$scripts/display_geometry.py" \
      --replace-fail 'libX11.so.6' '${lib.getLib libx11}/lib/libX11.so.6'
    substituteInPlace "$scripts/display_geometry.py" \
      --replace-fail 'libXrandr.so.2' '${lib.getLib libxrandr}/lib/libXrandr.so.2'

    # New messages must not blink the tray icon or highlight the taskbar entry. Wine blinks by
    # replacing IconPixmap, which Plasma ignores when IconName is set, so publish a fixed IconName
    # in place of Category. Renaming the X11 atom makes KWin ignore requests for attention.
    ${lib.getExe python3} - "$app/wine/lib/wine/x86_64-unix/winex11.so" <<'EOF'
    import pathlib
    import sys

    path = pathlib.Path(sys.argv[1])
    data = path.read_bytes()
    for old, new in [
        (b"\0Category\0ApplicationStatus\0", b"\0IconName\0wecom".ljust(28, b"\0")),
        (b"\0AttentionIconName\0", b"\0AttentionCategory\0"),
        (b"\0_NET_WM_STATE_DEMANDS_ATTENTION\0", b"\0_WECOM_IGNORE_DEMANDS_ATTENTION\0"),
        # submit_window_config: raising relative to a buried Wine sibling leaves the
        # active window behind Wayland apps. For Above, use CWStackMode alone.
        # Clear both pending fields via eax=0 to fit "cmp stack_mode,1; jb sbb".
        (
            bytes.fromhex("48 c7 83 18 03 00 00 00 00 00 00 c7 83 10 03 00 00 00 00 00 00 48 83 7d 18 01 19 c0"),
            bytes.fromhex("31 c0 48 89 83 18 03 00 00 89 83 10 03 00 00 83 7d 20 01 72 05 48 83 7d 18 01 19 c0"),
        ),
    ]:
        if data.count(old) != 1 or len(old) != len(new):
            sys.exit(f"winex11.so changed: {old!r}")
        data = data.replace(old, new)
    path.write_bytes(data)
    EOF

    # Debian uses a different SONAME for libpcap 1.x.
    patchelf --replace-needed libpcap.so.0.8 libpcap.so.1 "$app/wine/lib/wine/x86_64-unix/wpcap.so"

    makeWrapper "$app/start.sh" "$out/bin/wecom" \
      --run 'umask 077' \
      --prefix PATH : "${
        lib.makeBinPath [
          bash
          coreutils
          file
          glib.bin
          python
          util-linux
          xdg-utils
        ]
      }" \
      --prefix GI_TYPELIB_PATH : "${
        lib.makeSearchPath "lib/girepository-1.0" [
          (lib.getLib glib)
          (lib.getLib gst_all_1.gstreamer)
          (lib.getLib gst_all_1.gst-plugins-base)
        ]
      }" \
      --prefix GST_PLUGIN_SYSTEM_PATH_1_0 : "${
        lib.makeSearchPath "lib/gstreamer-1.0" [
          (lib.getLib gst_all_1.gstreamer)
          gst_all_1.gst-plugins-base
          gst_all_1.gst-plugins-good
          pipewire
          gst_all_1.gst-libav
        ]
      }" \
      --set-default LOCALE_ARCHIVE "${glibcLocales}/lib/locale/locale-archive" \
      --set-default XKB_CONFIG_ROOT "${xkeyboard-config}/share/X11/xkb" \
      --set-default XLOCALEDIR "${libx11}/share/X11/locale" \
      --set SDL_NO_SIGNAL_HANDLERS 1

    cp ${desktop}/share/applications/wecom.desktop "$out/share/applications/"
    runHook postInstall
  '';

  postFixup = ''
    autoPatchelf -- "$out"

    # Adding a runpath to the Wine executable exceeds the preloader's ELF header limit.
    wineLib="$out/lib/wecom/wine/lib"
    patchelf --add-rpath '${wineDlopenPath}' "$wineLib/libX11.so.6" "$wineLib/wine/x86_64-unix/"*.so
  '';

  meta = {
    description = "Community Linux package for WeCom with a bundled Wine runtime";
    homepage = "https://github.com/pujx233/wecom-linux";
    license = lib.licenses.unfree;
    mainProgram = "wecom";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
