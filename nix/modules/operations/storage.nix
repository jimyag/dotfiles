{ pkgs, ... }: {
  environment.systemPackages = with pkgs; [
    rclone
    restic
    s3cmd
    samba
    pv
  ];
}
