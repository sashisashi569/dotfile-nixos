# Machine-specific kernel and storage tweaks for sashi-letsnote
# (Panasonic CF-QV9, NVMe root behind LUKS).
{ ... }:

{
  # Let TRIM/discard reach the NVMe through dm-crypt and skip its workqueue,
  # matching sashi-main.  The generated hardware-configuration.nix stays
  # untouched.
  boot.initrd.luks.devices."luks-ae35c799-6103-44e9-b88c-34c717ccf1dd" = {
    allowDiscards = true;
    bypassWorkqueues = true;
  };
}
