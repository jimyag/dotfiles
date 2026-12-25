{ pkgs, ... }: {
  environment.systemPackages = with pkgs; [
    protobuf
    protoc-gen-go
    protoc-gen-go-grpc
    protoc-gen-go-vtproto
  ];
}
