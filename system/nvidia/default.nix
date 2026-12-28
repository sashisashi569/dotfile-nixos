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
    # rather than the slower 580 LTSB branch, with the upstream fixes for the
    # 620 GPU VA/DMA mapping corruption bug backported.  Under VRAM pressure
    # intermapRegisterDmaMapping failures corrupt the DevMemoryTable btree;
    # teardown then oopses in btreeUnlink or cycles the table and deadlocks
    # the RM lock (typically triggered by Proton/Vulkan games).  See
    # NVIDIA/open-gpu-kernel-modules issues #1540 and #1697.
    #
    # The fixes are still unmerged upstream:
    #   - PR #1542: keep the VirtualMemory in DevMemoryTable when a mapping
    #     insert fails
    #   - PR #1705: align partial VirtualMemory unmaps to the mapping page size
    #   - PR #1706: normalize sub-big-page shifted full VirtualMemory unmaps
    #     (rebased on #1705: they share helpers and conflict textually)
    #
    # Drop these patches once a fixed 620+ driver is available.
    package =
      let
        base = config.boot.kernelPackages.nvidiaPackages.stable;
      in
      base.overrideAttrs (old: {
        passthru = (old.passthru or { }) // {
          open = base.open.overrideAttrs (oldOpen: {
            patches = (oldOpen.patches or [ ]) ++ [
              ./patches/0001-mapping-list-keep-devm-memory-table-node-on-insert-failure.patch
              ./patches/0002-rm-align-partial-virtualmemory-unmaps.patch
              ./patches/0003-rm-normalize-shifted-full-virtualmemory-unmaps.patch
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
