# Irori's prebuilt Linux tarball, patched to run on NixOS.
# Version and per-system hashes live in sources.json, which update.sh rewrites.
{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  wrapGAppsHook3,
  makeWrapper,
  writeShellScriptBin,
  bubblewrap,
  umu-launcher,
  gtk3,
  webkitgtk_4_1,
  libsoup_3,
  glib,
  glib-networking,
  libayatana-appindicator,
  libxkbcommon,
  wayland,
  vulkan-loader,
  libGL,
  fontconfig,
  freetype,
  libx11,
  libxcb,
  udev,
  gst_all_1,
}:

let
  sources = lib.importJSON ./sources.json;
  inherit (sources) version;
  source =
    sources.${stdenv.hostPlatform.system}
      or (throw "irori: unsupported system ${stdenv.hostPlatform.system}");

  libs = [
    gtk3
    webkitgtk_4_1
    libsoup_3
    glib
    glib-networking
    libayatana-appindicator
    libxkbcommon
    wayland
    vulkan-loader
    libGL
    fontconfig
    freetype
    libx11
    libxcb
    udev
  ];

  # Upstream's bwrap shim: drops empty --setenv pairs, exposes the MangoHud
  # config, and keeps /run/current-system visible inside the umu sandbox.
  bwrapFix = writeShellScriptBin "bwrap" ''
    args=()
    home=""
    while [ $# -gt 0 ]; do
      if [ "$1" = -- ]; then
        cfg="$home/.config/MangoHud"
        if [ -n "$home" ] && [ -d "$cfg" ] && [ ! -L "$cfg" ]; then
          args+=(--ro-bind "$cfg" "$cfg")
        fi
        args+=("$@")
        break
      fi
      if [ "$1" = --setenv ] && [ "$3" = --setenv ]; then
        args+=("$1" "$2" "")
        shift 2
        continue
      fi
      if [ "$1" = --setenv ] && [ "$2" = HOME ]; then
        home="$3"
      fi
      args+=("$1")
      shift
      if [ "''${args[-1]}" = --tmpfs ] && [ "$1" = /run ]; then
        args+=("$1" --ro-bind-try /run/current-system /run/current-system)
        shift
      fi
    done
    exec ${bubblewrap}/bin/bwrap "''${args[@]}"
  '';
in
stdenv.mkDerivation {
  pname = "irori";
  inherit version;

  src = fetchurl {
    url = "https://github.com/irori-app/irori/releases/download/v${version}/Irori-${version}-linux${source.suffix}.tar.gz";
    inherit (source) hash;
  };

  sourceRoot = "Irori";

  nativeBuildInputs = [
    autoPatchelfHook
    wrapGAppsHook3
    makeWrapper
  ];

  buildInputs =
    libs
    ++ [ stdenv.cc.cc.lib ]
    ++ (with gst_all_1; [
      gstreamer
      gst-plugins-base
      gst-plugins-good
      gst-plugins-bad
      gst-libav
    ]);

  runtimeDependencies = map lib.getLib libs;

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    install -Dm755 irori irori-sign-in irori-session -t $out/bin
    install -Dm644 app.irori.Irori.desktop -t $out/share/applications
    install -Dm644 app.irori.Irori.svg -t $out/share/icons/hicolor/scalable/apps
    install -Dm644 app.irori.Irori.metainfo.xml -t $out/share/metainfo
    install -Dm644 LICENSE -t $out/share/licenses/irori

    # Inert unless added to services.displayManager.sessionPackages.
    install -Dm644 irori-session.desktop -t $out/share/wayland-sessions
    substituteInPlace $out/share/wayland-sessions/irori-session.desktop \
      --replace-fail "TryExec=irori-session" "TryExec=$out/bin/irori-session" \
      --replace-fail "Exec=irori-session" "Exec=$out/bin/irori-session"

    runHook postInstall
  '';

  preFixup = ''
    gappsWrapperArgs+=(
      --prefix PATH : ${lib.makeBinPath [ umu-launcher bwrapFix ]}
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath [ vulkan-loader ]}
    )
  '';

  # irori-session looks up irori on PATH, which a display manager may not set.
  postFixup = ''
    wrapProgram $out/bin/irori-session --set-default IRORI_BIN $out/bin/irori
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    HOME=$(mktemp -d) $out/bin/irori --version | grep -F "${version}"
    runHook postInstallCheck
  '';

  passthru.providedSessions = [ "irori-session" ];

  meta = {
    description = "A native game launcher that gathers your game libraries";
    homepage = "https://irori.app";
    license = lib.licenses.gpl3Plus;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
    mainProgram = "irori";
  };
}
