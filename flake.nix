{
  description = "asterope-cam: view the Asterope rover cameras live on any Linux laptop";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = { self, nixpkgs }:
    let
      systems = [ "x86_64-linux" "aarch64-linux" ];
      forAll = f: nixpkgs.lib.genAttrs systems (s: f nixpkgs.legacyPackages.${s});
    in {
      packages = forAll (pkgs: rec {
        asterope-cam = pkgs.writeShellApplication {
          name = "asterope-cam";
          runtimeInputs = [ pkgs.openssh pkgs.mpv pkgs.gnugrep ];
          text = builtins.readFile ./asterope-cam.sh;
        };
        default = asterope-cam;
      });
      apps = forAll (pkgs: rec {
        asterope-cam = { type = "app"; program = "${self.packages.${pkgs.system}.asterope-cam}/bin/asterope-cam"; };
        default = asterope-cam;
      });
    };
}
