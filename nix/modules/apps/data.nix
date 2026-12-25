{ pkgs, ... }: {
  environment.systemPackages = with pkgs; [
    duckdb
    postgresql_17
    redis
    sqlite
    mongodb-tools
  ];
}
