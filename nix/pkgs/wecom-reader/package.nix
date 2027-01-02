{ lib, stdenv }:
stdenv.mkDerivation {
  pname = "wecom-reader";
  version = "1";
  dontUnpack = true;
  buildPhase = ''
    $CC -O2 -Wall -o WeComReader ${./reader.c}
  '';
  installPhase = ''
    contents="$out/Applications/WeComReader.app/Contents"
    mkdir -p "$contents/MacOS"
    install -m 0755 WeComReader "$contents/MacOS/"
    install -m 0644 ${./Info.plist} "$contents/Info.plist"
  '';
  meta.platforms = lib.platforms.darwin;
}
