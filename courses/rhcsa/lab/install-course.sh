# Sourced by install.sh on cp1, as root, with LAB_DIR and LAB_USER set.

# sudo's secure_path on RHEL-family systems may leave out /usr/local/bin, where install.sh puts
# the command. A second link in /usr/bin makes "sudo rhcsa ..." work either way.
ln -sf "$LAB_DIR/rhcsa" /usr/bin/rhcsa
