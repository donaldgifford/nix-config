# The Blood toolchain (https://blood-lang.org), from upstream's release
# archives: the compiler, `blood-dev` and the precompiled standard library.
# Not in nixpkgs (added and reverted 2026-12-23 as too immature). The version
# and checksums are in sources.json: `just bump-blood [version]`.
#
# The binaries are installed untouched. The standard library only loads in the
# compiler binary it was built with, so nothing here may rewrite that binary:
# no strip, no patchelf. On NixOS it therefore runs through nix-ld, which both
# Linux hosts enable.
{
  lib,
  stdenv,
  stdenvNoCC,
  fetchurl,
  makeBinaryWrapper,
  clangStdenv,
  llvmPackages,
}:

let
  sources = lib.importJSON ./sources.json;
  inherit (sources) version;
  inherit (stdenvNoCC.hostPlatform) system isLinux;
  archive =
    sources.archives.${system} or (throw "blood ${version}: no release archive for ${system}");

  # Blood links with the system C compiler. macOS has the Xcode Command Line
  # Tools; NixOS has nothing at a standard path, so Linux gets a clang that
  # links with lld (Blood needs Clang 16+). BLOOD_CC in the environment wins.
  cc = clangStdenv.cc.override { inherit (llvmPackages) bintools; };
  wrapArgs = lib.optionalString isLinux "--set-default BLOOD_CC ${cc}/bin/cc";

  # The build sandbox has no /lib64 loader (nix-ld is a host feature), so the
  # check calls the loader directly.
  run = lib.optionalString isLinux "${stdenv.cc.bintools.dynamicLinker} ";
in
stdenvNoCC.mkDerivation {
  pname = "blood";
  inherit version;

  src = fetchurl {
    url = "https://github.com/anomalyco/blood/releases/download/v${version}/blood-${version}-${archive.host}.tar.gz";
    inherit (archive) sha256;
  };

  nativeBuildInputs = [ makeBinaryWrapper ];

  # The archive has no top-level directory; it is unpacked straight into $out.
  dontUnpack = true;
  dontConfigure = true;
  dontBuild = true;
  # Fixup would strip and patch the binaries; see the note at the top.
  dontFixup = true;

  # `blood` finds std-store next to its own executable, so the tree stays
  # together under libexec and bin/ holds wrappers.
  installPhase = ''
    runHook preInstall
    mkdir -p $out/libexec/blood $out/bin
    tar -xzf $src -C $out/libexec/blood
    for exe in blood blood-dev; do
      makeWrapper $out/libexec/blood/$exe $out/bin/$exe ${wrapArgs}
    done
    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    HOME=$TMPDIR ${run}$out/libexec/blood/blood --version | grep -F "${version}"
    runHook postInstallCheck
  '';

  meta = {
    description = "Compiler and tooling for the Blood programming language";
    homepage = "https://blood-lang.org";
    license = lib.licenses.mit;
    platforms = lib.attrNames sources.archives;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    mainProgram = "blood";
  };
}
