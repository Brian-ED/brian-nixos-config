{
  lib,
  appimageTools,
  fetchurl,
}:
let
  version = "1.0.0";
in appimageTools.wrapType2 {
  inherit version;
  pname = "todool";

  src = fetchurl {
    url = "https://mktwsk.com/downloads/todool/${version}/Todool-${version}-linux-x86_64.AppImage";
    hash = "sha256-4WriZRGqInrj+RF0d/IEqA5STScALHDoXkOteOiaRbc=";
  };

  meta = {
    license = lib.licenses.unfree;
    platforms = [ "x86_64-linux" ];
  };
}
