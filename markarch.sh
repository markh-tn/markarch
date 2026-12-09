#!/usr/bin/env bash

clear
echo -ne "
---------------------------------
---Mark's Arch Install Script----
---------------------------------
"
echo "The installation will now begin."
sleep 3s
clear
echo -ne "
---------------------------------
---Mark's Arch Install Script----
---------------------------------

"
echo -ne "Installation Type:
[1] Normal installation (Includes web browser, LibreOffice, media player, and other utilities.)
[2] Libre installation (Similar to normal installation, but with FOSS alternatives)
[3] Minimal installation (Includes web browser and basic utilities.)
"
read INSTYPE
clear
echo -ne "
---------------------------------
-Choose your Desktop Environment-
---------------------------------
"
echo -ne "
[1] Cinnamon
[2] XFCE
[3] LXQT
[4] GNOME
[5] KDE Plasma
[6] None (Install it yourself)
"
read DECHOICE
clear
echo -ne "
---------------------------------
-----Hardware Configuration------
---------------------------------
"
lsblk -d
echo "Type the Full Name of the drive you wouldl ike to install Arch Linux on"
read DEVNAME
case "$DEVNAME" in
    nvme0n1|nvme0n2) PART="${DEVNAME}p" ;;
    sda|sdb) PART="$DEVNAME" ;;
    *)
        echo "Disk $DEVNAME is not supported at this time."
        echo "Exiting Installation..."
        sleep 5s
        exit 1
        ;;
esac
echo "Do you want to install VirtualBox Guest Additions? [Y/n]"
read VIRBOX
clear
echo -ne "
---------------------------------
--------User Configuration-------
---------------------------------

"
echo "What will you call this computer?"
read PCNAME

echo "Create your username:"
read USER

echo "Create a secure password:"
read -s PASS
clear
echo -ne "
---------------------------------
-------Application Choices-------
---------------------------------
"
echo -ne "Choose your web browser:
[1] Firefox
[2] Chromium
[3] Vivaldi (Has some proprietary code)
[4] Brave
[5] Floorp
[6] Thorium
[7] Google Chrome (Proprietary)
[8] Microsoft Edge (Proprietary)
"
read WEBCHOICE
case "$WEBCHOICE" in
    1) BROWSER="firefox" ;;
    2) BROWSER="chromium" ;;
    3) BROWSER="vivaldi" ;;
    4) BROWSER="brave-bin" ;;
    5) BROWSER="floorp" ;;
    6) BROWSER="thorium-browser-bin" ;;
    7) BROWSER="google-chrome" ;;
    8) BROWSER="microsoft-edge-stable-bin" ;;
esac

echo -ne "Choose your code editor (Nano and Vim are pre-installed):
[0] Default (Nano and Vim)
[1] Neovim
[2] GNU Emacs
[3] VSCodium
[4] Visual Studio Code (Proprietary)
[5] Cursor (Proprietary)
"
read CODECHOICE
if [ -z "$CODECHOICE" ] || [ "$CODECHOICE" = "0" ]; then
    CODECHOICE="nano vim"
fi
case "$CODECHOICE" in
    1) CODECHOICE="neovim" ;;
    2) CODECHOICE="emacs" ;;
    3) CODECHOICE="vscodium-bin" ;;
    4) CODECHOICE="visual-studio-code-bin" ;;
    5) CODECHOICE="cursor-appimage" ;;
esac
clear
echo -e "\033[31m If you continue all data will be erased from $DEVNAME, this is your final warning. Continue? [Y/n]\033[0m"
read FINALWARNING
if [ "$FINALWARNING" = "n" ] || [ "$FINALWARNING" = "N" ]; then
    echo "Installation has been aborted."
    exit
fi

echo -ne "
---------------------------------
-----Configuring Main Drive------
---------------------------------
"
umount -A --recursive /mnt
# For UEFI
parted -s /dev/$DEVNAME mklabel gpt
parted -s /dev/$DEVNAME mkpart primary fat32 1MB 500MB
parted -s /dev/$DEVNAME mkpart primary linux-swap 500MB 1.5GB
parted -s /dev/$DEVNAME mkpart primary ext4 1.5GB 100%
parted -s /dev/$DEVNAME set 1 boot on
mkfs.fat -F 32 /dev/"$PART"1
mkswap /dev/"$PART"2
mkfs.ext4 /dev/"$PART"3
swapon /dev/"$PART"2
mount /dev/"$PART"3 /mnt
mount --mkdir /dev/"$PART"1 /mnt/boot/efi

echo -ne "
---------------------------------
------Installing Arch Linux------
---------------------------------
"
pacstrap /mnt base base-devel linux linux-firmware linux-headers nano vi sudo grub efibootmgr os-prober mtools inetutils  --noconfirm --needed
# Network and Bluetooth Stuff that'll probably be needed
pacstrap /mnt bluez bluez-utils blueman networkmanager network-manager-applet wireless_tools --noconfirm --needed

genfstab -U /mnt >> /mnt/etc/fstab

echo -ne "
---------------------------------
---Installing GRUB Bootloader----
---------------------------------
"
# Hand the answers to the chroot through a root-only file. printf %q escapes
# them so passwords and names with special characters survive intact.
(
umask 077
printf 'DEVNAME=%q\nUSER=%q\nPASS=%q\nPCNAME=%q\nDECHOICE=%q\nBROWSER=%q\nCODECHOICE=%q\nINSTYPE=%q\nVIRBOX=%q\n' \
    "$DEVNAME" "$USER" "$PASS" "$PCNAME" "$DECHOICE" "$BROWSER" "$CODECHOICE" "$INSTYPE" "$VIRBOX" > /mnt/root/markarch.vars
)
# The quoted 'EOF' stops the outer shell from expanding variables in this
# block; they expand inside the chroot, after the vars file is loaded.
arch-chroot /mnt /bin/bash <<'EOF'
source /root/markarch.vars
rm -f /root/markarch.vars
grub-install --efi-directory=/boot/efi --target=x86_64-efi --bootloader-id=arch --recheck
# Also install to the fallback path EFI/BOOT/BOOTX64.EFI. Firmware that loses or
# ignores the "arch" boot entry (VirtualBox does this) boots from here instead.
grub-install --efi-directory=/boot/efi --target=x86_64-efi --removable --recheck
grub-mkconfig -o /boot/grub/grub.cfg

echo -ne "
---------------------------------
-Setting up Language and Locale--
---------------------------------
"

sed -i 's/^#en_US.UTF-8 UTF-8/en_US.UTF-8 UTF-8/' /etc/locale.gen
locale-gen
echo "LANG=en_US.UTF-8" >> /etc/locale.conf
ln -sf /usr/share/zoneinfo/America/New_York /etc/localtime
hwclock --systohc

echo -ne "
---------------------------------
----------Creating User----------
---------------------------------
"

useradd -m -G wheel,storage,audio,power -s /bin/bash "$USER"
# Let the wheel group use sudo (with a password). Only this one line is uncommented.
sed -i 's/^# %wheel ALL=(ALL:ALL) ALL$/%wheel ALL=(ALL:ALL) ALL/' /etc/sudoers
printf '%s:%s\n' "$USER" "$PASS" | chpasswd
printf 'root:%s\n' "$PASS" | chpasswd
unset PASS
# Temporary rule so makepkg -si can install AUR packages without a password
# prompt during setup. Removed again before the script finishes.
echo "$USER ALL=(ALL) NOPASSWD: /usr/bin/pacman" > /etc/sudoers.d/10-markarch-install
chmod 440 /etc/sudoers.d/10-markarch-install

echo -ne "
---------------------------------
------Network Configuration------
---------------------------------
"

sysctl kernel.hostname=$PCNAME
echo "$PCNAME" >> /etc/hostname
echo "127.0.0.1     localhost" >> /etc/hosts
echo "::1     localhost" >> /etc/hosts
echo "127.0.1.1     $PCNAME.localdomain     $PCNAME" >> /etc/hosts
systemctl enable NetworkManager bluetooth

echo -ne "
---------------------------------
---Audio & Video Configuration---
---------------------------------
"

pacman -S pulseaudio pulseaudio-alsa pavucontrol xorg htop archlinux-wallpaper git --noconfirm --needed

if [ "$DECHOICE" = "1" ]; then
    pacman -S gnome-terminal mousepad cinnamon lightdm lightdm-gtk-greeter ristretto --noconfirm --needed
    systemctl enable lightdm
elif [ "$DECHOICE" = "2" ]; then
    pacman -S xfce4 xfce4-goodies lightdm lightdm-gtk-greeter --noconfirm --needed
    systemctl enable lightdm
elif [ "$DECHOICE" = "3" ]; then
    pacman -S lxqt sddm mousepad ristretto --noconfirm --needed
    systemctl enable sddm
elif [ "$DECHOICE" = "4" ]; then
    pacman -S gnome gnome-extra gdm --noconfirm --needed
    systemctl enable gdm
elif [ "$DECHOICE" = "5" ]; then
    pacman -S plasma kde-applications sddm --noconfirm --needed
    systemctl enable sddm
else
    echo "No Desktop Environment has been selected, skipping.."
fi


# Wallpaper setup
case "$DECHOICE" in
1|2|3|4|5)
mkdir -p /usr/share/backgrounds/markarch
curl -fsSL https://raw.githubusercontent.com/markh-tn/markarch/main/markarchwallpaper.png -o /usr/share/backgrounds/markarch/markarchwallpaper.png
chmod 644 /usr/share/backgrounds/markarch/markarchwallpaper.png

# Users can change the wallpaper afterwards and it wont be reset
cat > /usr/local/bin/markarch-wallpaper <<'WALL'
#!/usr/bin/env bash
WALLPAPER=/usr/share/backgrounds/markarch/markarchwallpaper.png
DONE="${XDG_CONFIG_HOME:-$HOME/.config}/markarch-wallpaper-set"
[ -f "$DONE" ] && exit 0
[ -f "$WALLPAPER" ] || exit 0

wait_for() {
    for _ in $(seq 1 30); do
        pgrep -u "$(id -u)" -x "$1" >/dev/null && return 0
        sleep 1
    done
    return 1
}

DESKTOP="$(echo "$XDG_CURRENT_DESKTOP" | tr '[:upper:]' '[:lower:]')"
case "$DESKTOP" in
    *cinnamon*)
        gsettings set org.cinnamon.desktop.background picture-uri "file://$WALLPAPER" || exit 1
        gsettings set org.cinnamon.desktop.background picture-options zoom
        ;;
    *gnome*)
        gsettings set org.gnome.desktop.background picture-uri "file://$WALLPAPER" || exit 1
        gsettings set org.gnome.desktop.background picture-uri-dark "file://$WALLPAPER"
        gsettings set org.gnome.desktop.background picture-options zoom
        ;;
    *xfce*)
        wait_for xfdesktop || exit 1
        sleep 2
        PROPS="$(xfconf-query -c xfce4-desktop -l | grep '/last-image$')"
        if [ -z "$PROPS" ]; then
            for MON in $(xrandr --listmonitors | awk 'NR>1 {print $NF}'); do
                PROPS="$PROPS /backdrop/screen0/monitor$MON/workspace0/last-image"
            done
        fi
        [ -n "$PROPS" ] || exit 1
        for P in $PROPS; do
            xfconf-query -c xfce4-desktop -p "$P" -n -t string -s "$WALLPAPER"
            xfconf-query -c xfce4-desktop -p "${P%last-image}image-style" -n -t int -s 5
        done
        ;;
    *lxqt*)
        wait_for pcmanfm-qt || exit 1
        pcmanfm-qt --set-wallpaper="$WALLPAPER" --wallpaper-mode=zoom || exit 1
        ;;
    *kde*|*plasma*)
        wait_for plasmashell || exit 1
        sleep 3
        plasma-apply-wallpaperimage "$WALLPAPER" || exit 1
        ;;
    *)
        exit 0
        ;;
esac

mkdir -p "$(dirname "$DONE")"
touch "$DONE"
WALL
chmod 755 /usr/local/bin/markarch-wallpaper

cat > /etc/xdg/autostart/markarch-wallpaper.desktop <<'WALL'
[Desktop Entry]
Type=Application
Name=markarch wallpaper
Exec=/usr/local/bin/markarch-wallpaper
NoDisplay=true
WALL
;;
esac

if [ "$BROWSER" = "firefox" ] || [ "$BROWSER" = "chromium" ] || [ "$BROWSER" = "vivaldi" ]; then
    pacman -S "$BROWSER" --noconfirm --needed
elif [ "$BROWSER" = "brave-bin" ] || [ "$BROWSER" = "google-chrome" ] || [ "$BROWSER" = "microsoft-edge-stable-bin" ] || [ "$BROWSER" = "thorium-browser-bin" ] || [ "$BROWSER" = "floorp" ]; then
    sudo -u "${USER}" sh -c "cd /home/$USER && git clone https://aur.archlinux.org/${BROWSER}.git && cd ${BROWSER} && makepkg -si --noconfirm"
    rm -rf /home/$USER/$BROWSER
fi
if [ "$CODECHOICE" = "neovim" ] || [ "$CODECHOICE" = "emacs" ] || [ "$CODECHOICE" = "nano vim" ]; then
    pacman -S $CODECHOICE --noconfirm --needed
elif [ "$CODECHOICE" = "vscodium-bin" ] || [ "$CODECHOICE" = "cursor-appimage" ] || [ "$CODECHOICE" = "visual-studio-code-bin" ]; then
    sudo -u $USER sh -c "cd /home/$USER && git clone https://aur.archlinux.org/${CODECHOICE}.git && cd ${CODECHOICE} && makepkg -si --noconfirm"
    rm -rf /home/$USER/$CODECHOICE
fi

if [ "$INSTYPE" != "2" ]; then
    rm -f /etc/sudoers.d/10-markarch-install
fi
if [ "$VIRBOX" = "y" ]; then
    mkdir /home/$USER/Desktop
    (cd /home/$USER/Desktop && curl -s https://raw.githubusercontent.com/markh-tn/markarch/main/installvboxga.sh -o VirtualBoxGuestAdditions.sh)
    chmod +x /home/$USER/Desktop/VirtualBoxGuestAdditions.sh
    echo "VirtualBox Guest Additions Install Script is located at /home/$USER/Desktop/VirtualBoxGuestAdditions.sh"
fi

if [ "$INSTYPE" = "3" ]; then
    
echo -ne "
---------------------------------
---Mark's Arch Install Script----
---------------------------------
"
echo "Installation Completed! Remove the installation media and reboot"
echo "Have fun! :)"
exit

elif [ "$INSTYPE" = "1" ]; then
echo -ne "
---------------------------------
--------Installing Extras--------
---------------------------------
"
pacman -S vlc libreoffice-fresh flatpak qbittorrent spotify-launcher fastfetch gimp remind discord bitwarden --noconfirm --needed
echo 'alias neofetch="fastfetch -c paleofetch.jsonc"' >> /home/$USER/.bashrc


elif [ "$INSTYPE" = "2" ]; then
echo -ne "
---------------------------------
-----Installing FOSS Extras------
---------------------------------
"
pacman -S vlc flatpak fastfetch gimp remind bitwarden libreoffice-fresh element-desktop --noconfirm --needed
echo 'alias neofetch="fastfetch -c paleofetch.jsonc"' >> /home/$USER/.bashrc
sudo -u $USER sh -c "cd /home/$USER && git clone https://aur.archlinux.org/spotube-bin.git && cd /home/$USER/spotube-bin && makepkg -si --noconfirm"
rm -rf /home/$USER/spotube-bin
rm -f /etc/sudoers.d/10-markarch-install

fi

echo -ne "
---------------------------------
---Mark's Arch Install Script----
---------------------------------
"
echo "Installation Completed! Remove the installation media and reboot"
echo "Have fun! :)"
EOF
exit
