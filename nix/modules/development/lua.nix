{ pkgs, ... }: {
  environment.systemPackages = with pkgs; [
    lua
    (lib.lowPrio luajit) # Both Lua runtimes provide bin/lua.
  ];
}
