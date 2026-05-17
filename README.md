
# Installation av Arch Linux med script

Detta är mitt försök att automatisera så mycket som möjligt av arch installationen. Tanken var att det skulle bli så lite handpåläggning som möjligt, men vissa steg kräver lite handpåläggning såsom:

- Sätta upp lösenord för SSH innan installationen
- Låsa upp den krypterade rooten innan körning av `after_reboot.sh`

## Förberedelser

1. Starta den virtuella maskinen med Arch Linux ISO-filen.
2. Sätt ett lösenord på root-användaren med: `passwd`
3. *(Valfritt) Anslut till den virtuella maskinen och se om du kan komma åt root via SSH.*
4. Kör därefter skriptet `install.sh` lokalt på din host dator.
5. När installationen är klar kan du därefter köra `after_reboot.sh`.

## Skriptens funktionalitet

Även om installationen enligt uppgiften är uppdelad i flera delar har jag valt att låta dem köras efter varandra för att göra processen "mer automatiserad".

### `install.sh`

Det som gör så att systemet känns lite "mer automatiserad" för att det:

- Kör `pre_chroot.sh` via ssh och sen väntar tills det har körts klart.
- Kör därefter `chroot.sh` via samma ssh session.

### `pre_chroot.sh`

Ansvarar för systemförberedelser innan chroot-miljön används:

- Partitionering och formatering av diskar med hjälp av `sfdisk`
- Kryptering i LUKS2
- Montering av filsystem, (FAT32, ext4)
- Installation av grundläggande paket via `pacstrap`
- Generering av `fstab`, som beskriver vilket filsystem som är monterade och var

### `chroot.sh`

Utför en grundläggande systemkonfiguration:

- Inställningar av språk, tidszon, datum och tid
- Konfiguration av `mkinitcpio` via hooks för att beskriva systemets uppbyggnad speciellt viktigt att lägga till sd-encrypt i hooks för att kunna öppna LUKS partitionen
- Installation och konfiguration av GRUB, som fungerar som bootloader och bestämmer vilket operativsystem som ska startas vid uppstart

### `after_reboot.sh`

- Skapar logfil till /logs/post_boot för att underlätta felsökning.
- Kopierar filer till Arch VMen, via scp. (secure copy)
- Installerar och kontrollerar nätverkstjänster som systemd-networkd och systemd-resolved
- Installerar GNOME med tillhörande fönster hanteringsverktyget GDM.
- Installerar terminalskal såsom starship och ohmyzsh ([Extra uppgift: Lyxprompt](#extra-uppgift-lyxprompt))
- Installerar fönsterhanteraren Sway och waybar ([Extra uppgift: Sway och waybar](#extra-uppgift-sway-och-waybar))
- Installerar Borg ([Extra uppgift: Borg backup](#extra-uppgift-borg-backup))
- Installerar och startar systemctl tjänsten cronie för att möjliggöra cronjobs i archvm för schemalagd backup.
- Tar bort joni ifrån sudoers som gjordes i chroot för att underlätta icke-interaktiv installations process

![gnome-startup](./img/gnome.png)

## Förslag på förbättringar i skriptet

- Flytta variabler till en separat fil för användaranpassning - Skapa en `VARS.sh` i `/lib/`  som innehåller globala variabler för installationen, t ex. partitioneringsinställningar, användarnamn, lösenord. Så att användaren själv kan anpassa installationen innan skriptet körs.

## Utmaningar under installation

- Noggrannhet och planeringen krävs - Att läsa och förstå uppgiften i förväg underlättar. Man t ex ändrar partitioneringen eller lägger till en extra hårddisk utan att justrera skripten korrekt så kan variabler ge fel och på så vis skapa monteringspunkter som blir felaktiga.
- Se över scriptens idempotent kapacitet och andra brister som kan få scripten att krasha om de körs flera gånger i följd.
- Se över om det går att bryta ut vissa delar till funktioner för att inte skapa för invecklade och långa skript-filer

## Extra uppgift: Lyxprompt

## Oh-My-Zsh

1. För att installera Oh-My-Zsh så behöver man grund paket zsh som installeras via valfri pakethanterare, i dettafall pacman.

   ```bash
   sudo pacman -S zsh
   ```

2. Installera curl om paketet saknas:

   ```bash
   sudo pacman -S curl
   ```

3. Installera Oh-My-Zsh.

   ```bash
   sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"
   ```

4. För att byta tema så gör man det lättast genom att få till
    `$HOME/.zshrc`
5. Sedan öppna det i valfri texteditor och ändra raden: `ZSH_THEME=""` till önskat tema kan väljas i [ohmyzsh github repository](https://github.com/ohmyzsh/ohmyzsh/wiki/themes)

## Starship

1. För bästa resultat rekommenderas nerd fonts av Starship. Detta kräver en AUR-hanterare, exempelvis  [yay pakethanterare ifrån github](https://github.com/Jguer/yay)

2. Installera yay:

   ```bash
   sudo pacman -S --needed git base-devel
   git clone https://aur.archlinux.org/yay.git
   cd yay
   makepkg -si
   ```

3. Installera Nerd Fonts via pakethanteraren yay:

   ```bash
   yay -S ttf-firacode-nerd
   ```

4. Installera Starship:

   ```bash
   curl -sS https://starship.rs/install.sh | sh
   ```

5. Installera preset-tema:

   ```bash
   starship preset pastel-powerline -o ~/.config/starship.toml
   ```

6. Lägg sedan till `eval "$(starship init bash)"` i `.bashrc` för att initiera starship varje gång ett bash-skal öppnas

## Extra uppgift: Sway och waybar

1. Installera sway och waybar:

   ```bash
   pacman -S --needed sway waybar
   ```

2. Installera foot som är default terminalen för sway:

   ```bash
   pacman -S foot
   ```

3. Kopiera grund configs ifrån /etc/sway/config

   ```bash
   mkdir -p ~/config/sway
   cp /etc/sway/config ~/config/sway/config
   ```

Lägg till `exec_always waybar` i `~/config/sway/config`  för att waybar alltid skall köras när sway startar.

Ändra därefter mod-key i `~/config/sway/config` till ALT eftersom Windows-knappen oftas tas upp av host-datorn.

```bash
set $mod Mod1
```

- Öppna foot genom att trycka på `$mod+ENTER`
- Skapa `$mod+shift+q` för att ta bort fönster
- För fullscreen `$mod+f`
- Flytta emellan fönster `$mod+H` för att flytta till vänster `$mod+l` för att flytta sig till höger.

## Extra uppgift: Borg backup

För denna uppgift valde jag borg backup för det kändes som att en del forum rekommenderade det för "Enterprise" backuper. Borg kör även med deduplicering vilket liknar hur docker hanterar sina layers (lager) för att hantera eventuella förändringar i datan.

En nackdel med borgbackup är att den inte arbetar med snapshots på samma sätt som andra backuplösningar.

Jag började med att installera en till VM i `libvirt.sh` med hjälp av VM-verktyget [virt-install](https://man.archlinux.org/man/virt-install.1).

Därefter så orkestrerade jag min operativ installation med Ubuntu Server 24.04 med hjälp av [autoinstall](https://canonical-subiquity.readthedocs-hosted.com/en/latest/reference/autoinstall-reference.html).

Sedan så kompilerade jag YAML-filen som jag skapat i `libvirt.sh` med hjälp av cloud-localds för att skapa en iso-fil som VM kunde mata och därefter cloud-init funktionen i Ubuntu server kunde läsa.

För att enkelt kunna ansluta till VMen så satte jag även en fast IP-adress med virsh med hjälp av `qemu:///system net-update add ip-dhcp-host`.

När detta var klart så skapade jag två filer i `/lib` en som jag döpte till `bootstrap_borg.sh` och en som jag döpte till `borg-backup.sh` båda dessa filer kopieras till arch VMen för att sedan lägga `borg-backup.sh` i `/usr/local/sbin/` och låta `bootstrap_borg.sh` läggas i home för den skall köras interaktivt av användaren joni.

### `bootstrap_borg.sh`

- Förbereder systemet och konfigurerar så att root senare kan köra backup-tjänsten via `borg-backup.sh`

### `borg-backup.sh`

- Körs av root från `/usr/local/sbin` och kopierar användaren jonis hemkatalog `/home/joni`
- Loggar backupen till `/var/log/borg-backup.log`
- Körs automatiskt via cron var femte minut.
