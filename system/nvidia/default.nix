# NVIDIA renderer stack.  Imported only by hosts that actually have an NVIDIA
# GPU; the laptop uses the graphics baseline without this module.
{
  config,
  lib,
  pkgs,
  ...
}:

{
  services.xserver.videoDrivers = [ "nvidia" ];

  hardware.nvidia = {
    modesetting.enable = true;
    open = true;
    nvidiaSettings = true;

    # Use the latest driver (620.85.02 open kernel modules in nixpkgs stable)
    # with the complete ogkm-experimental 620.85.02 series (207 patches on
    # top of the upstream tag, commit c507de99) applied to the open kernel
    # modules.
    #
    # The series keeps sysmem/shared-memory fallback working under VRAM
    # pressure (sysmem allocation failure and fragmentation fixes, GEM
    # fallback/backoff), fixes the VRAM-pressure VA/DMA unmap and
    # DevMemoryTable corruption bugs (PRs #1483, #1542, #1705, #1706), and
    # fixes page flip/display stalls.  It supersedes the three individually
    # backported patches previously stored in ./patches/.
    #
    # Regenerate ogkm-620.85.02-series.patch by stripping the mbox headers
    # from patches/620.85.02/*.patch of kakra/ogkm-experimental in series
    # order (see that repo's patches/620.85.02/series).
    package =
      let
        base = config.boot.kernelPackages.nvidiaPackages.stable;
      in
      base.overrideAttrs (old: {
        passthru = (old.passthru or { }) // {
          open = base.open.overrideAttrs (oldOpen: {
            patches = (oldOpen.patches or [ ]) ++ [
              ./patches/ogkm-620.85.02-series.patch
            ];
          });
        };
      });
  };

  # VA-API bridge for NVDEC hardware video decoding, plus the OpenCL ICD
  # loader (the implementation comes from the NVIDIA driver).
  hardware.graphics.extraPackages = with pkgs; [
    nvidia-vaapi-driver
    ocl-icd
  ];

  # The NVIDIA driver ships its OpenCL implementation and ICD
  # (libnvidia-opencl.so + nvidia.icd), but the ICD only lands under
  # /run/opengl-driver/etc, which ocl-icd does not scan.  Register it in the
  # standard vendor directory so c2me-ocl and other OpenCL apps find it.
  environment.etc."OpenCL/vendors/nvidia.icd".source =
    "${config.hardware.nvidia.package}/etc/OpenCL/vendors/nvidia.icd";

  environment.sessionVariables = {
    LIBVA_DRIVER_NAME = "nvidia";
    LIBVA_DRIVERS_PATH = "/run/opengl-driver/lib/dri";
    LD_LIBRARY_PATH = "/run/opengl-driver/lib";
    MOZ_DISABLE_RDD_SANDBOX = "1";
    NVD_BACKEND = "direct";
    GBM_BACKEND = "nvidia-drm";
    __GLX_VENDOR_LIBRARY_NAME = "nvidia";
  };
}
