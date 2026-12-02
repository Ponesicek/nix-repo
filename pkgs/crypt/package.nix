# Crypt, Anomaly's local-first mail client (dev channel; there is no stable Linux build
# yet). Upstream's official .deb. Bumped by ./update.sh, which only writes a new hash
# after the release metadata's Ed25519 signature checks out against keys/.
#
# `inbox` is both the app and the background mail server (`inbox --serve`); run the
# server as a user service (see the README).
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
  ];
in
stdenv.mkDerivation {
  pname = "crypt";
  inherit (sources) version;

  src = fetchurl { inherit (sources) url hash; };

  nativeBuildInputs = [
    dpkg
    autoPatchelfHook
    makeWrapper
  ];
  buildInputs = [ stdenv.cc.cc.lib ];

  unpackPhase = ''
    runHook preUnpack
    dpkg-deb -x $src .
    runHook postUnpack
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p $out
    cp -r usr/. $out/
    substituteInPlace $out/share/applications/ly.anoma.inbox.desktop \
      --replace-fail /usr/bin/inbox $out/bin/inbox
    runHook postInstall
  '';

  postFixup = ''
    for bin in inbox inboxctl; do
      wrapProgram $out/bin/$bin \
        --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath runtimeLibs} \
        --prefix PATH : ${lib.makeBinPath [ xdg-utils ]}
    done
  '';

  passthru.updateScript = ./update.sh;

  meta = {
    description = "Local-first mail client for Gmail and IMAP (dev channel)";
    homepage = "https://anoma.ly/crypt/";
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "inbox";
  };
}
