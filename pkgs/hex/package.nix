# Hex: local voice dictation (Linux beta). Upstream's prebuilt .deb, so nothing compiles
# here; nixpkgs' anomaly-hex lags behind and upstream's own flake builds from source.
# The runtime environment mirrors upstream's nix/package.nix. Bumped by ./update.sh.
{
  lib,
  stdenv,
  fetchurl,
  dpkg,
  autoPatchelfHook,
  makeWrapper,
  symlinkJoin,
  vulkan-loader,
  openssl,
  alsa-lib,
  alsa-plugins,
  pipewire,
  wayland,
  libxkbcommon,
  fontconfig,
  libxcb,
  libx11,
  libxcursor,
  libxi,
  libva,
  curl,
  wl-clipboard,
  wtype,
  ffmpeg-headless,
}:

let
  sources = lib.importJSON ./sources.json;
  # dlopen()ed at runtime, so no DT_NEEDED entry finds them
  runtimeLibs = [
    vulkan-loader
    alsa-lib
    wayland
    libxkbcommon
    fontconfig
    libxcb
    libx11
    libxcursor
    libxi
    pipewire # Annotate
    libva # Annotate
  ];
  alsaPlugins = symlinkJoin {
    name = "hex-alsa-plugins";
    paths = [
      "${pipewire}/lib/alsa-lib"
      "${alsa-plugins}/lib/alsa-lib"
    ];
  };
  runtimePackages = [
    curl
    wl-clipboard
    wtype
    ffmpeg-headless # Annotate
  ];
in
stdenv.mkDerivation {
  pname = "hex";
  inherit (sources) version;

  src = fetchurl { inherit (sources) url hash; };

  nativeBuildInputs = [
    dpkg
    autoPatchelfHook
    makeWrapper
  ];
  buildInputs = [
    stdenv.cc.cc.lib
    vulkan-loader
    openssl
    libxkbcommon
    alsa-lib
  ];

  unpackPhase = ''
    runHook preUnpack
    dpkg-deb -x $src .
    runHook postUnpack
  '';

  # the .deb's systemd unit points at /usr/bin; the Home Manager module writes its own
  installPhase = ''
    runHook preInstall
    mkdir -p $out
    cp -r usr/bin usr/share $out/
    substituteInPlace $out/share/applications/anomaly.hex.desktop \
      --replace-fail "Exec=/usr/bin/hex" "Exec=$out/bin/hex"
    runHook postInstall
  '';

  postFixup = ''
    wrapProgram $out/bin/hex \
      --prefix PATH : ${lib.makeBinPath runtimePackages} \
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath runtimeLibs} \
      --set ALSA_PLUGIN_DIR ${alsaPlugins}
  '';

  passthru.updateScript = ./update.sh;

  meta = {
    description = "Local-first voice dictation (Linux beta), upstream's prebuilt build";
    homepage = "https://anoma.ly/hex/";
    license = lib.licenses.mit;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "hex";
  };
}
