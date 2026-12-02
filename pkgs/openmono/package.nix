# OpenMono (openmono.com), Anomaly's Iosevka-based mono font: the full family
# (9 weights x 5 widths) plus the Nerd Fonts build ("OpenMono Nerd", 4 styles) for
# terminal/bar icons. Bumped by ./update.sh.
{
  lib,
  stdenvNoCC,
  fetchurl,
  unzip,
}:

let
  sources = lib.importJSON ./sources.json;
  zip =
    name: hash:
    fetchurl {
      url = "https://github.com/anomalyco/openmono/releases/download/v${sources.version}/${name}-${sources.version}.zip";
      inherit hash;
    };
in
stdenvNoCC.mkDerivation {
  pname = "openmono";
  inherit (sources) version;

  srcs = [
    (zip "OpenMono" sources.hashes.OpenMono)
    (zip "OpenMonoNerd" sources.hashes.OpenMonoNerd)
  ];
  sourceRoot = ".";
  nativeBuildInputs = [ unzip ];

  installPhase = ''
    runHook preInstall
    install -Dm644 -t $out/share/fonts/truetype/openmono OpenMono-*/ttf/*.ttf
    install -Dm644 -t $out/share/fonts/truetype/openmono-nerd OpenMonoNerd-*/ttf/*.ttf
    install -Dm644 OpenMono-*/OFL.txt $out/share/licenses/openmono/OFL.txt
    runHook postInstall
  '';

  passthru.updateScript = ./update.sh;

  meta = {
    description = "Open source mono font by Anomaly, built on Iosevka (incl. Nerd Fonts build)";
    homepage = "https://openmono.com";
    changelog = "https://github.com/anomalyco/openmono/releases/tag/v${sources.version}";
    license = lib.licenses.ofl;
    platforms = lib.platforms.all;
  };
}
