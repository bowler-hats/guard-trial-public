# One disposable VM: a fresh overlay on a read-only base disk, one job, then the VM powers off and the container ends.
set -euo pipefail
echo "container: uid=$(id -u) groups=$(id -G) $(grep CapEff /proc/self/status) $(grep NoNewPrivs /proc/self/status) root-fs-writable=$(touch /x 2>/dev/null && echo yes || echo no)"
qemu-img create -q -f qcow2 -F qcow2 -b /base/base.img /vm/disk.img 30G
cp /job/user-data /vm/user-data; printf 'instance-id: %s\nlocal-hostname: vm\n' "$RANDOM$RANDOM" > /vm/meta-data
genisoimage -quiet -output /vm/seed.iso -volid cidata -joliet -rock /vm/user-data /vm/meta-data
exec qemu-system-x86_64 -enable-kvm -cpu host,vmx=off,svm=off -smp "${CPUS:-4}" -m "${MEM:-8G}" -nographic -no-reboot -nodefaults -serial stdio \
  -drive file=/vm/disk.img,if=virtio,cache=unsafe,discard=unmap -drive file=/vm/seed.iso,if=virtio,format=raw,readonly=on \
  -netdev user,id=n -device virtio-net-pci,netdev=n -device virtio-rng-pci
