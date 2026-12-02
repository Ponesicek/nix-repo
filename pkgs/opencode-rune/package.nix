# OpenCode (Rune): the OpenCode desktop app rewritten in Rust on Rune (dev channel, the
# only one upstream has). Upstream's official .deb, which also bundles the `opencode`
# CLI/server it runs (share/opencode-rune/opencode-cli). Bumped by ./update.sh.
#
# Linux updates are manual upstream, so the app never tries to replace itself.
{
  lib,
  stdenv,
  fetchurl,
  dpkg,
  autoPatchelfHook,
  makeWrapper,
  vulkan-loader,
  wayland,
  libxkbcommon,
  fontconfig,
  libxcb,
  libx11,
  libxcursor,
  libxi,
  alsa-lib,
  xdg-utils,
}:

let
  sources = lib.importJSON ./sources.json;
  # Rune dlopen()s all of these, so no DT_NEEDED entry finds them
  runtimeLibs = [
    vulkan-loader
    wayland
    libxkbcommon
    fontconfig
    libxcb
    libx11
    libxcursor
    libxi
    alsa-lib
  ];
in
stdenv.mkDerivation {
  pname = "opencode-rune";
  inherit (sources) version;

  src = fetchurl { inherit (sources) url hash; };

  nativeBuildInputs = [
    dpkg
    autoPatchelfHook
    makeWrapper
  ];
  buildInputs = [ stdenv.cc.cc.lib ];

  # opencode-cli is a Bun single-file executable: its JavaScript rides inside the ELF,
  # and stripping would cut it off
  dontStrip = true;

  unpackPhase = ''
    runHook preUnpack
    dpkg-deb -x $src .
    runHook postUnpack
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p $out
    cp -r usr/. $out/
    rm $out/share/opencode-rune/apparmor-profile # Ubuntu only
    substituteInPlace $out/share/applications/opencode-rune.desktop \
      --replace-fail "Exec=opencode-rune" "Exec=$out/bin/opencode-rune"
    runHook postInstall
  '';

  # the app finds its CLI at <bin>/../share/opencode-rune/opencode-cli, which still
  # holds for the wrapped binary in bin/
  postFixup = ''
    wrapProgram $out/bin/opencode-rune \
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath runtimeLibs} \
      --prefix PATH : ${lib.makeBinPath [ xdg-utils ]}
  '';

  passthru.updateScript = ./update.sh;

  meta = {
    description = "OpenCode desktop app, native Rust on Rune (dev channel)";
    homepage = "https://github.com/anomalyco/opencode-rune";
    license = lib.licenses.mit;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "opencode-rune";
  };
}
