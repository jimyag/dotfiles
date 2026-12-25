{ pkgs, ... }: {
  environment.systemPackages = with pkgs; [
    ffmpeg
    hugo
    pandoc
    graphviz
    imagemagick
    poppler-utils
    resvg
    yt-dlp
    doctoc
    libwebp
    libavif
    libjxl
  ];
}
