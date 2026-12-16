# Ubuntu fresh install

Use Ubuntu 22.04 or 24.04 on amd64.
Run these commands from a desktop terminal as your normal user.

## Get the repo

Install Git if you need it.

```bash
sudo apt install git
```

Run each line in order.

```bash
git clone https://github.com/iamchoking/dev-choking.git ~/dev-choking
cd ~/dev-choking/ubuntu
```

## `ubuntu-basic.sh`

```bash
bash ubuntu-basic.sh
```

- Updates Ubuntu packages.
- Installs Terminator, htop, gedit, and GitHub CLI.
- Sets the repo owner's Git identity and loads the repo's Bash aliases in new terminals.

For dual boot, see the [Ubuntu dual-boot guide](../dual-boot/UBUNTU.md).

## `apps-essential.sh`

```bash
bash apps-essential.sh
```

Installs Google Chrome and Visual Studio Code.

## `apps-optional.sh`

```bash
bash apps-optional.sh
```

- Installs Codex CLI.
- Installs `thefuck` through APT. With the Bash aliases loaded, type `fuck`
  after a failed command to run the first suggested correction without a prompt.
- Installs WineHQ and KakaoTalk through [`scripts/kakaotalk.sh`](scripts/kakaotalk.sh).
  The script sets Korean fonts and adds KakaoTalk to the app menu and desktop.
- Sets up Korean input on GNOME through [`scripts/korean-input.sh`](scripts/korean-input.sh).
  The script replaces the input sources with Korean (Hangul) and prints a restore command.
- Installs Flameshot on GNOME through [`scripts/flameshot.sh`](scripts/flameshot.sh).
  Press **Super+Shift+S** to capture and annotate.
  Press **Ctrl+C** to copy or **Ctrl+S** to save.

Sign out and back in to load Korean input.
Press **Shift+Space** or **한/영** to switch languages.
Sign in to Codex and KakaoTalk when you first open them.

Use `--repair-korean` to repair KakaoTalk fonts or `--create-launcher` to rebuild its shortcuts.

## Other tools

### GitHub SSH access

Run this if you need to clone private repos over SSH.
Choose **SSH** when GitHub CLI asks.

```bash
gh auth login
```

See the [SSH guide](GIT-SSH.md) for manual key setup.

### `raisim.sh` and `raisim-gym-torch-env.sh`

The first script builds Raisim.
The second sets up raisimGymTorch.

Get a [Raisim license](https://forms.gle/4bcS2GByKYdeKxmn7).
Run `./linux_raisimCheckMyMachine` if you need a machine ID.
Save the license as `~/Downloads/activation.raisim`.

```bash
bash raisim.sh
bash raisim-gym-torch-env.sh
```

### `ros2-foxy.sh`

Installs ROS 2 Foxy on Ubuntu 20.04.

```bash
bash ros2-foxy.sh
```
