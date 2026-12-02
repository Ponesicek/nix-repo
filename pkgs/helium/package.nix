# Helium browser, upstream's official x86_64 tarball. Bumped by ./update.sh, which
# only writes a new hash after the tarball's signature checks out against keys/.
{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  makeWrapper,
  wrapGAppsHook3,
  gtk4,
  alsa-lib,
  at-spi2-atk,
  at-spi2-core,
  atk,
  cairo,
  cups,
  dbus,
  expat,
  fontconfig,
  freetype,
  gdk-pixbuf,
  glib,
  gtk3,
  libGL,
  libdrm,
  libgbm,
  libpulseaudio,
  libva,
  libvdpau,
  libx11,
  libxcb,
  libxcomposite,
  libxcursor,
  libxdamage,
  libxext,
  libxfixes,
  libxi,
  libxkbcommon,
  libxrandr,
  libxrender,
  libxscrnsaver,
  libxshmfence,
  libxtst,
  libuuid,
  mesa,
  nspr,
  nss,
  pango,
  pipewire,
  systemd,
  vulkan-loader,
  wayland,
  # extra flags, e.g. "--password-store=gnome-libsecret"
  commandLineArgs ? "",
}:

let
  sources = lib.importJSON ./sources.json;
in
stdenv.mkDerivation {
  pname = "helium";
  inherit (sources) version;

  src = fetchurl {
    url = "https://github.com/imputnet/helium-linux/releases/download/${sources.version}/helium-${sources.version}-x86_64_linux.tar.xz";
    inherit (sources) hash;
  };

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
    wrapGAppsHook3 # GSettings schemas etc. for the GTK file chooser
  ];

  buildInputs = [
    alsa-lib
    at-spi2-atk
    at-spi2-core
    atk
    cairo
    cups
    dbus
    expat
    fontconfig
    freetype
    gdk-pixbuf
    glib
    gtk3
    libGL
    libdrm
    libgbm
    libpulseaudio
    libx11
    libxcb
    libxcomposite
    libxcursor
    libxdamage
    libxext
    libxfixes
    libxi
    libxkbcommon
    libxrandr
    libxrender
    libxscrnsaver
    libxshmfence
    libxtst
    libuuid
    mesa
    nspr
    nss
    pango
    pipewire
    systemd
    vulkan-loader
    wayland
  ];

  # Qt file pickers; Helium falls back to GTK without them
  autoPatchelfIgnoreMissingDeps = [
    "libQt5Core.so.5"
    "libQt5Gui.so.5"
    "libQt5Widgets.so.5"
    "libQt6Core.so.6"
    "libQt6Gui.so.6"
    "libQt6Widgets.so.6"
  ];

  dontWrapGApps = true; # applied to our own wrapper below instead

  installPhase = ''
    runHook preInstall

    mkdir -p $out/opt/helium
    cp -r . $out/opt/helium

    install -Dm644 helium.desktop $out/share/applications/helium.desktop
    install -Dm644 product_logo_256.png $out/share/icons/hicolor/256x256/apps/helium.png

    runHook postInstall
  '';

  # after gappsWrapperArgs exist (they are collected just before fixup)
  postFixup = ''
    # upstream's helium-wrapper only sets LD_LIBRARY_PATH; do that here plus the
    # libraries Chromium dlopen()s at runtime (GTK for the system theme / dark mode and
    # file dialogs, GL, VA-API, audio, screen sharing)
    mkdir -p $out/bin
    makeWrapper $out/opt/helium/helium $out/bin/helium \
      "''${gappsWrapperArgs[@]}" \
      --set CHROME_WRAPPER $out/bin/helium \
      --set CHROME_VERSION_EXTRA nix \
      --prefix LD_LIBRARY_PATH : "$out/opt/helium:${
        lib.makeLibraryPath [
          gtk3
          gtk4
          libGL
          libva
          libvdpau
          pipewire
          alsa-lib
          libpulseaudio
          vulkan-loader
        ]
      }" \
      --add-flags "--ozone-platform-hint=auto" \
      --add-flags ${lib.escapeShellArg commandLineArgs}
  '';

  passthru.updateScript = ./update.sh;

  meta = {
    description = "Private, fast, and honest web browser based on ungoogled-chromium";
    homepage = "https://helium.computer";
    changelog = "https://github.com/imputnet/helium-linux/releases/tag/${sources.version}";
    license = lib.licenses.gpl3Only;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "helium";
  };
}
