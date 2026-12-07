{ stdenv
, lib
, fetchurl
, unzip
, patchelf
, libusb1
, glibc
, evdi
}:

stdenv.mkDerivation rec {
  pname = "smi-usb-display";
  version = "2.24.9.0";

  src = fetchurl {
    url = "https://www.siliconmotion.com/downloads/SMI-USB-Display-for-Linux-v${version}.zip";
    hash = "sha256-X+CXNGoFTeUlnE1SITY4J0454xipnUSv+kEzjoFNlXc=";
  };

  nativeBuildInputs = [ unzip patchelf ];

  unpackPhase = ''
    unzip $src -d unpacked
    tail -n +715 unpacked/SMIUSBDisplay-driver.${version}.run > payload.gz
    mkdir -p extracted
    gunzip < payload.gz | tar xf - -C extracted
  '';

  dontBuild = true;

  installPhase = ''
    runHook preInstall

    mkdir -p $out/bin $out/lib $out/share/smi-usb-display/firmware

    # Install firmware files
    for fw in Bootloader0.bin Bootloader1.bin firmware0.bin USBDisplay770.bin USBDisplay.bin; do
      install -m 0644 "extracted/$fw" "$out/share/smi-usb-display/firmware/"
    done

    # Create libevdi.so.1 symlink (evdi only ships libevdi.so)
    ln -s ${evdi}/lib/libevdi.so $out/lib/libevdi.so.1
    ln -s ${evdi}/lib/libevdi.so $out/lib/libevdi.so.0
    ln -s ${evdi}/lib/libevdi.so $out/lib/libevdi.so

    # Use system libusb1 — the bundled libusb lacks udev support needed
    # for hotplug detection of USB display devices.

    # Install and patch the manager binary
    install -m 0755 extracted/x64/SMIUSBDisplayManager $out/bin/
    patchelf --set-interpreter "$(cat $NIX_CC/nix-support/dynamic-linker)" \
      $out/bin/SMIUSBDisplayManager
    patchelf --set-rpath "$out/lib:${lib.makeLibraryPath [ glibc stdenv.cc.cc.lib libusb1 ]}" \
      $out/bin/SMIUSBDisplayManager

    # Install optional log capture tool
    install -m 0755 extracted/x64/SMIFWLogCapture $out/bin/ || true
    patchelf --set-interpreter "$(cat $NIX_CC/nix-support/dynamic-linker)" \
      $out/bin/SMIFWLogCapture || true
    patchelf --set-rpath "$out/lib:${lib.makeLibraryPath [ glibc stdenv.cc.cc.lib libusb1 ]}" \
      $out/bin/SMIFWLogCapture || true

    runHook postInstall
  '';

  meta = with lib; {
    description = "Silicon Motion USB Display driver (SM770/SM770A/SM772/SM76x)";
    homepage = "https://www.siliconmotion.com";
    license = licenses.unfree;
    platforms = [ "x86_64-linux" ];
    maintainers = [ ];
  };
}
