{ makeDesktopItem, google-chrome }:
makeDesktopItem {
  name = "notion";
  desktopName = "Notion";
  exec = "${google-chrome}/bin/google-chrome-stable --app=https://www.notion.so/";
  icon = "google-chrome";
  categories = [ "Office" ];
}
