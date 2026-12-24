{
  upstream,
  src,
  writeText,
}:
upstream.overrideAttrs (old: {
  passthru = (old.passthru or { }) // {
    archives = (builtins.fromJSON (builtins.readFile (src + "/data/runtime-profiles.json"))).archives;
  };
  # The fork added a closing brace just before receiveVoice().
  patches = map (
    patch:
    if baseNameOf patch == "feature-options.patch" then
      writeText "feature-options.patch" (
        builtins.replaceStrings [ "         panel(ic, ic->propertyFor(&factory_));" ] [ "     }" ] (
          builtins.readFile patch
        )
      )
    else
      patch
  ) old.patches;
})
