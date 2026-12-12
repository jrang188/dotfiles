{
  lib,
  stdenv,
  fetchFromGitHub,
  fetchPnpmDeps,
  pnpmConfigHook,
  pnpm_10,
  nodejs,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "unocss-language-server";
  version = "0.1.9";

  src = fetchFromGitHub {
    owner = "xna00";
    repo = "unocss-language-server";
    tag = "v${finalAttrs.version}";
    hash = "sha256-t4Qa1atVXB1EZRdJ0eDzeoYsuIzNE5sLMbLZp45EKKE=";
  };

  pnpmDeps = fetchPnpmDeps {
    inherit (finalAttrs) pname version src;
    pnpm = pnpm_10;
    fetcherVersion = 3;
    hash = "sha256-vGSr+nLtV189QVoe1cKZoX+sUhTlqOe+EgurnXHCILY=";
  };

  nativeBuildInputs = [
    pnpmConfigHook
    pnpm_10
    nodejs
  ];

  buildPhase = ''
    runHook preBuild
    pnpm build
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p $out/{bin,lib/unocss-language-server}
    cp -r out node_modules package.json bin $out/lib/unocss-language-server/

    chmod +x $out/lib/unocss-language-server/bin/index.js
    ln -s $out/lib/unocss-language-server/bin/index.js $out/bin/unocss-language-server

    runHook postInstall
  '';

  meta = {
    description = "Language server for UnoCSS";
    homepage = "https://github.com/xna00/unocss-language-server";
    license = lib.licenses.mit;
    mainProgram = "unocss-language-server";
    platforms = lib.platforms.unix;
  };
})
