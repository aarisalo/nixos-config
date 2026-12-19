{ pkgs, ...}:

let
  version = "1.0.104";
  pname = "exiled-exchange-2";

  src = pkgs.fetchurl {
    url = "https://github.com/Kvan7/Exiled-Exchange-2/releases/download/v${version}/Exiled-Exchange-2-${version}.AppImage";
    hash = "sha256:3fa46bd23b579dadeea780346d0b55b89c05ea332aa3332350aa3450b27b7996";
  };

  exiled-exchange-2 = pkgs.appimageTools.wrapType2 rec {
    inherit pname version src;

    meta = {
      description = "PoE 2 price checker and trade helper";
      homepage = "https://github.com/Kvan7/Exiled-Exchange-2";
      downloadPage = "https://github.com/Kvan7/Exiled-Exchange-2/releases";
      platforms = [ "x86_64-linux" ];
      mainProgram = pname;
    };
  };
in  

{
  environment.systemPackages = [exiled-exchange-2];
}