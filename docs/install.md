# Install Alien

Choose one method below. The [prebuilt toolchains](https://github.com/alienlang/alien/releases/latest) include `alien`, `alien-compiler`, `alien-run`, `alien-fmt` and the [standard library](../lib/README.md). You can compile a `.aln` file from any directory without cloning the repository.

- **Linux:** x86-64 or ARM64.
- **macOS:** Apple Silicon, macOS 14 or later. Install the Xcode Command Line Tools to link programs. The shell installer detects Apple Silicon even under Rosetta.
- **Windows and Intel Macs:** no native packages. On Windows, use a supported Linux environment such as WSL 2. You can also [cross-compile Windows x64 programs](windows.md) from Linux or macOS. The Windows guide says which runtime features work there. The Windows installer is disabled until [native tools pass their release checks](designs/compiler/release-distribution.md#windows-promotion-checklist). See [Windows file access](https://github.com/alienlang/alien/issues/16) and [Unicode paths](https://github.com/alienlang/alien/issues/17).

## Shell Installer

The [installer](../install.sh) uses `curl`, `tar`, `gzip` and either `sha256sum` or `shasum`. It verifies the download before extracting it, tests the tools and switches the active version only after the checks pass.

```sh
curl -fsSL https://alienlang.github.io/alien/install.sh | sh
```

Open a new shell or run `~/.alien/bin/alien --version` immediately. By default, the installer adds `~/.alien/bin` to your shell profile. To read the script first, select a release and leave your profile unchanged:

```sh
curl -fsSL https://alienlang.github.io/alien/install.sh -o install.sh
```

Inspect `install.sh`, then run:

```sh
ALIEN_VERSION=v0.1.0 ALIEN_INSTALL="$HOME/.alien" sh install.sh --no-modify-path
export PATH="$HOME/.alien/bin:$PATH"
```

`ALIEN_INSTALL` must be an absolute path. Rerun the installer without `ALIEN_VERSION` to upgrade to the latest stable release. Previous copies stay under `toolchains/`; the `current` link identifies the active one.

## Homebrew

The [Alien tap](https://github.com/alienlang/homebrew-tap) selects the archive and checksum for your machine.

```sh
brew install alienlang/tap/alien
alien --version
```

## npm and npx

With Node.js and npm, try the [CLI](https://www.npmjs.com/package/@alienlang/cli) without a global install:

```sh
npx @alienlang/cli --version
```

For persistent commands, run `npm install -g @alienlang/cli`. Keep npm's optional dependencies enabled: one matching platform package supplies the native tools and library. No postinstall script downloads binaries.

## Run a Program

Save this as `hello.aln`:

```aln
(def xa-cli-main () -> i64 !io (print "Hello, Alien!") 0)
```

<details><summary>View in Alien-H (<code>.alh</code>)</summary>

```rust
pub fn xa_cli_main() -> i64 !io {
  print("Hello, Alien!");
  0
}
```

</details>

Run the script, or compile and run a standalone executable. Both print `Hello, Alien!`.

```sh
alien-run hello.aln
alien --file hello.aln --bin hello
./hello
```

## Verify an Archive Manually

In an empty directory, select the asset for your host: `alien-linux-x86_64.tar.gz`, `alien-linux-aarch64.tar.gz` or `alien-darwin-arm64.tar.gz`. This example uses Linux x86-64. Stop on any error.

```sh
(
  set -eu
  base=https://github.com/alienlang/alien/releases/download/v0.1.0
  asset=alien-linux-x86_64.tar.gz
  curl -fsSLO "$base/SHA256SUMS.txt"
  curl -fsSLO "$base/$asset"
  awk -v f="$asset" '$2 == f {print; n++} END {exit n!=1}' SHA256SUMS.txt > selected.sha256
  if command -v sha256sum >/dev/null; then
    sha256sum -c selected.sha256
  else
    shasum -a 256 -c selected.sha256
  fi
  tar -xzf "$asset"
  ./alien/bin/alien --version
)
```

Keep the extracted `alien/` directory intact when moving it. The checksum detects corruption, not a compromised publisher.

## Build From Source

For repository examples, tests or additional tools, use a Linux x86-64 or Apple Silicon macOS host with Git, Make and a C11 compiler. On Linux, install the C development headers and math library. On macOS, use the Xcode Command Line Tools.

```sh
git clone https://github.com/alienlang/alien.git
cd alien
make bootstrap
./build/alien --version
```

A source checkout reports `alien dev`. Run commands starting with `build/` from the repository root. See the [CLI reference](cli-and-tooling.md) for other build targets and the [beginner tutorial](tutorial.md) for a complete example.

## Uninstall

- **Shell installer:** remove the `# Alien toolchain` PATH entries from the shell profiles the installer reported. Inspect `~/.alien` (or your custom prefix) and remove only the installer-owned links and toolchains. Delete the whole directory only if it contains nothing else you want to keep. Reopen your shell.
- **Homebrew:** run `brew uninstall alienlang/tap/alien`. To remove the tap too, run `brew untap alienlang/tap`.
- **npm:** run `npm uninstall -g @alienlang/cli`. A one-off `npx` command does not install a global command.
- **Manual archive:** remove the extracted toolchain directory and any PATH entry you added.
