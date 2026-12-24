{ lib
, stdenv
, fetchurl
, makeBinaryWrapper
, autoPatchelfHook
, libxcb
, bash
, fd
, ripgrep
, python3
}:

let
  sources = builtins.fromJSON (builtins.readFile ./sources.json);
  platforms = builtins.fromJSON (builtins.readFile ./platforms.json);
  system = stdenv.hostPlatform.system;
in
stdenv.mkDerivation {
  pname = "pi-coding-agent";
  inherit (sources) version;

  src = fetchurl {
    url = "https://github.com/earendil-works/pi/releases/download/v${sources.version}/${platforms.${system}.asset}";
    # The updater leaves out the hash when a release has no Intel macOS archive.
    hash = sources.hashes.${system} or (throw
      "Pi ${sources.version} has no ${system} build. Install an earlier version tag instead: https://github.com/sadjow/pi-nix#intel-macs");
  };

  sourceRoot = "pi";
  dontBuild = true;
  # Bun's embedded program and upstream macOS signatures must survive fixup.
  dontStrip = true;
  dontPatchShebangs = true;
  dontFixDarwinDylibNames = true;

  nativeBuildInputs = [ makeBinaryWrapper ]
    ++ lib.optionals stdenv.hostPlatform.isLinux [ autoPatchelfHook ];
  # Pi's bundled X11 clipboard helper links libxcb.
  buildInputs = lib.optionals stdenv.hostPlatform.isLinux [ stdenv.cc.cc.lib libxcb ];

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/libexec/pi" "$out/bin"
    cp -R . "$out/libexec/pi/"
    makeBinaryWrapper "$out/libexec/pi/pi" "$out/bin/pi" \
      --set PI_PACKAGE_DIR "$out/libexec/pi" \
      --set-default PI_SKIP_VERSION_CHECK 1 \
      --set-default PI_TELEMETRY 0 \
      --prefix PATH : ${lib.makeBinPath [ bash fd ripgrep ]}
    runHook postInstall
  '';

  doInstallCheck = true;
  nativeInstallCheckInputs = [ python3 ];
  installCheckPhase = ''
    runHook preInstallCheck
    python3 ${./tests/smoke.py} "$out/bin/pi" "${sources.version}"
    runHook postInstallCheck
  '';

  meta = {
    description = "Extensible terminal coding agent with multi-provider support";
    homepage = "https://pi.dev";
    changelog = "https://github.com/earendil-works/pi/releases/tag/v${sources.version}";
    license = lib.licenses.mit;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = builtins.attrNames platforms;
    mainProgram = "pi";
  };
}
