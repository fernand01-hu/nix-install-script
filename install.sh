#!/bin/bash
set -e 

echo "--- 1. Pre-flight Checks ---"
# Check for internet
ping -c 1 google.com > /dev/null 2>&1 || { echo "Error: No internet. Connect WiFi first!"; exit 1; }

echo "--- 2. Wiping NVMe ---"
# Zap handles both GPT and MBR structures
sgdisk --zap-all /dev/nvme0n1
sync && sleep 2

echo "--- 3. Partitioning ---"
# 1G EFI (ef00), then remainder Linux (8300)
sgdisk -n 1:0:+1G -t 1:ef00 -c 1:"EFI" /dev/nvme0n1
sgdisk -n 2:0:0 -t 2:8300 -c 2:"NIXOS" /dev/nvme0n1
sync && sleep 2
# Force kernel to reload partition table
partprobe /dev/nvme0n1
sync && sleep 2

echo "--- 4. Formatting ---"
mkfs.fat -F 32 -n EFI /dev/nvme0n1p1
# -f forces XFS to overwrite if it sees old data
mkfs.xfs -f -L NIXOS /dev/nvme0n1p2

echo "--- 5. Mounting ---"
# We mount to /mnt (the standard NixOS install point)
mount /dev/disk/by-label/NIXOS /mnt
mkdir -p /mnt/boot
mount /dev/disk/by-label/EFI /mnt/boot

echo "--- 6. Pulling Config & Hardware ---"
rm -rf /tmp/shin
git clone --depth 1 https://github.com/linuxmobile/shin /tmp/shin
cd /tmp/shin

# Generate YOUR hardware config (crucial for Dell drivers)
nixos-generate-config --dir /tmp/shin
# Remove the template config so the Flake takes over
rm -f configuration.nix

echo "--- 7. The Final Install ---"
# Using --no-channel-copy to avoid the "Operation not permitted" bug
# Using --root /mnt to explicitly tell it where the drive is
nixos-install --root /mnt --no-channel-copy --flake .#aesthetic: