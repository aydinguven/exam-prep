#!/usr/bin/env bash
# Creates the three @@CODE@@ lab VMs (cp1, w1, w2) on a Proxmox VE host.
# Run as root on the Proxmox host:   bash create-lab.sh
# Safe to re-run: existing VMs and the template are left alone.
set -euo pipefail

# ---- Settings: edit these to match your network and storage ------------------
STORAGE="local-lvm"            # Proxmox storage for VM disks (must allow disk images)
BRIDGE="vmbr0"                 # Network bridge on your LAN
GATEWAY="192.168.1.1"          # Your LAN gateway
DNS="192.168.1.1"              # DNS server for the VMs
PREFIX="24"                    # Netmask length
IP_CP1="@@IP_CP1@@"         # Three free addresses outside your DHCP range
IP_W1="@@IP_W1@@"
IP_W2="@@IP_W2@@"
ID_TEMPLATE=@@ID_TEMPLATE@@               # Free VM ids
ID_CP1=@@ID_CP1@@
ID_W1=@@ID_W1@@
ID_W2=@@ID_W2@@
LAB_USER="@@LAB_USER@@"
PUBKEY_FILE="/root/@@CMD@@-lab/my-pc.pub"   # Public ssh key of the PC you will work from
# -----------------------------------------------------------------------------

# The app's Lab setup wizard writes its answers to lab.conf; they override the values above.
if [ -f /root/@@CMD@@-lab/lab.conf ]; then . /root/@@CMD@@-lab/lab.conf; fi

WORKDIR="/root/@@CMD@@-lab"
IMAGE_URL="@@IMAGE_URL@@"
IMAGE="$WORKDIR/@@IMAGE_FILE@@"
# An image the user downloaded themselves is used where it lies.
case "$IMAGE_URL" in /*) IMAGE="$IMAGE_URL" ;; esac
LAB_KEY="$WORKDIR/id_ed25519"

die() { echo "ERROR: $*" >&2; exit 1; }

command -v qm >/dev/null || die "qm not found. Run this on the Proxmox host as root."
[ "$(id -u)" -eq 0 ] || die "Run as root."
mkdir -p "$WORKDIR"
[ -s "$PUBKEY_FILE" ] || die "Put your PC's public ssh key in $PUBKEY_FILE first (see the Lab setup page in the app)."

# A key the nodes use to reach each other (ssh w1 from cp1, and the @@CMD@@ tool).
[ -f "$LAB_KEY" ] || ssh-keygen -q -t ed25519 -N "" -C "@@CMD@@-lab" -f "$LAB_KEY"
cat "$PUBKEY_FILE" "$LAB_KEY.pub" >"$WORKDIR/authorized_keys"

if ! qm status "$ID_TEMPLATE" >/dev/null 2>&1; then
  case "$IMAGE_URL" in /*) [ -s "$IMAGE" ] || die "The @@OS_NAME@@ image $IMAGE is not on this host. Copy it there, or correct the path in Lab setup." ;; esac
  if [ ! -s "$IMAGE" ]; then
    echo "Downloading @@OS_NAME@@ cloud image ..."
    # Download to a .part file so an interrupted download is never mistaken for the image.
    wget $([ -t 2 ] && echo "-q --show-progress" || echo "-nv --show-progress --progress=dot:giga") -O "$IMAGE.part" "$IMAGE_URL"
    mv "$IMAGE.part" "$IMAGE"
  fi
  echo "Creating template $ID_TEMPLATE ..."
  qm create "$ID_TEMPLATE" --name @@TEMPLATE@@ --memory 2048 --cores 2 --cpu host \
    --net0 "virtio,bridge=$BRIDGE" --scsihw virtio-scsi-pci --ostype l26
  qm set "$ID_TEMPLATE" --scsi0 "$STORAGE:0,import-from=$IMAGE"
  qm set "$ID_TEMPLATE" --ide2 "$STORAGE:cloudinit"
  qm set "$ID_TEMPLATE" --boot order=scsi0
  qm set "$ID_TEMPLATE" --serial0 socket --vga serial0
  qm template "$ID_TEMPLATE"
else
  echo "Template $ID_TEMPLATE exists, reusing it."
fi

make_vm() {
  local id="$1" name="$2" ip="$3" mem="$4"
  if qm status "$id" >/dev/null 2>&1; then
    echo "VM $id ($name) exists, leaving it alone."
    return
  fi
  echo "Creating $name ($id) at $ip ..."
  qm clone "$ID_TEMPLATE" "$id" --name "$name" --full
  qm set "$id" --cores 2 --memory "$mem" \
    --ciuser "$LAB_USER" --sshkeys "$WORKDIR/authorized_keys" \
    --ipconfig0 "ip=$ip/$PREFIX,gw=$GATEWAY" --nameserver "$DNS"
  qm resize "$id" scsi0 30G
#@@BEGIN EXTRA_DISKS
  # Empty disks for the course's storage tasks.
  n=1
  for gb in @@EXTRA_DISKS@@; do
    qm set "$id" --scsi$n "$STORAGE:$gb"
    n=$((n + 1))
  done
#@@END EXTRA_DISKS
  qm start "$id"
}

make_vm "$ID_CP1" cp1 "$IP_CP1" 4096
make_vm "$ID_W1" w1 "$IP_W1" 4096
make_vm "$ID_W2" w2 "$IP_W2" 4096

SSH="ssh -i $LAB_KEY -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=5 -o LogLevel=ERROR"

for ip in "$IP_CP1" "$IP_W1" "$IP_W2"; do
  echo -n "Waiting for $ip "
  for _ in $(seq 1 90); do
    if $SSH "$LAB_USER@$ip" "cloud-init status --wait >/dev/null 2>&1; true" 2>/dev/null; then
      echo " up"
      continue 2
    fi
    echo -n "."
    sleep 4
  done
  die "$ip did not come up. Check the VM console in Proxmox and your network settings at the top of this script."
done

for ip in "$IP_CP1" "$IP_W1" "$IP_W2"; do
  echo "Setting up names and keys on $ip ..."
  # Names for each other, and the shared lab key so nodes can ssh to one another.
  # cloud-init may rebuild /etc/hosts from its template at every boot, so write both files.
  for f in /etc/hosts /etc/cloud/templates/hosts.@@HOSTS_FAMILY@@.tmpl; do
    $SSH "$LAB_USER@$ip" "[ -f $f ] || exit 0; sudo sed -i '/# @@CMD@@-lab/d' $f && printf '%s cp1 # @@CMD@@-lab\n%s w1 # @@CMD@@-lab\n%s w2 # @@CMD@@-lab\n' '$IP_CP1' '$IP_W1' '$IP_W2' | sudo tee -a $f >/dev/null"
  done
  scp -q -i "$LAB_KEY" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null "$LAB_KEY" "$LAB_USER@$ip:.ssh/id_ed25519"
  $SSH "$LAB_USER@$ip" "chmod 600 ~/.ssh/id_ed25519 && printf 'Host cp1 w1 w2\n  StrictHostKeyChecking accept-new\n' > ~/.ssh/config && chmod 600 ~/.ssh/config"
  # A node that was rebuilt has a new host key; forget the old ones so ssh between nodes keeps working.
  $SSH "$LAB_USER@$ip" "for h in cp1 w1 w2 $IP_CP1 $IP_W1 $IP_W2; do ssh-keygen -R \$h >/dev/null 2>&1; done; true"
done

cat <<EOF

Lab VMs are ready:
  cp1  $IP_CP1   (control plane, 2 vCPU, 4 GB)
  w1   $IP_W1   (worker, 2 vCPU, 4 GB)
  w2   $IP_W2   (worker, 2 vCPU, 4 GB)

From your PC:  ssh $LAB_USER@$IP_CP1
Next: take a snapshot (./snap.sh save fresh-vms), then follow "Build the cluster" in the app.
EOF
