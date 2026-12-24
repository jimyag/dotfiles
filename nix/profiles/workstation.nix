let
  roles = import ../roles.nix;
in
{
  imports = with roles; [
    base
    terminal
    developer
    operations
    data
    android
    media
    maker
    desktop
    office
    agents
  ];
}
