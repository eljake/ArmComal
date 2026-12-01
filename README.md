# OpenCOMAL project

OpenCOMAL is a nostalgia project for people who grew up with microcomputers, but it is also a fun way for kids (and everyone else) to learn about programming. You can learn structured programming, debugging, etc.

**This repository is a macOS / Apple Silicon (arm64) port of [oz1ktx/OpenCOMAL](https://github.com/oz1ktx/OpenCOMAL).** All credit for OpenCOMAL itself goes to its original authors and maintainers; the changes here only add macOS build support (see [Building on macOS](#building-on-macos-apple-silicon)).

This project is a fork of OpenCOMAL from Darren Bane https://github.com/poldy/OpenCOMAL which was forked from Christian Pietsch https://github.com/pietsch/OpenCOMAL


## Status

This is a modern C++20 reconstruction of OpenCOMAL, originally built for microcomputers. It features:

- **Qt6 IDE** with syntax highlighting, multi-tab editor, and integrated run/debug workflow
- **Full COMAL execution** with modern AST-based runtime, supporting numberless programs
- **Z80 / CP/M-style assembly path** for assembling and running `.asm` / `.z80` / `.s` and raw `.com` programs
- **Graphical output** via 13 DRAW commands (lines, circles, rectangles, text, color, fill, etc.)
- **Audio support** (TONE + PLAY with ABC notation subset)
- **Debug facilities** including breakpoints, variable inspection, call-stack tracing, and SPAWN-based concurrency
- **Assembly debug views** including source-level stepping, line breakpoints, registers, flags, memory, and disassembly for paused Z80 programs
- **LSP integration** enabling real-time diagnostics and IDE features
- **Language Server Protocol** for VS Code, Kate, Vim, and other LSP-compatible editors

### Known Limitations

- **CURSOR command** — Text positioning at screen coordinates not implemented (PRINT and graphics commands available as alternatives)
- **Variable modification in debugger** — Read-only inspection of variables during breakpoints (planned enhancement)
- **Windows support** — Currently Linux/Unix only; Windows port requires Qt I/O abstraction work
- **Conditional breakpoints** — Basic breakpoint support only; conditional variants planned
- **CP/M compatibility** — The Z80 runtime currently implements only a limited BDOS subset, so many real CP/M `.COM` binaries will not run yet
- **Find/Replace** — Editor has syntax highlighting and navigation but not Find/Replace (future enhancement)


## Building

In order to build OpenCOMAL on Linux, do the following

Before building, you need to install the following

GCC 15, CMake 3.16+, cpack, Qt6, QScintilla for Qt6, libncurses-dev, libreadline-dev, qt6-base-dev, qt6-svg-dev, libqscintilla2-qt6-dev, qt6-qtmultimedia-dev, fluidsynth-dev

If you use Fedora, the packages are named -devel instead of -dev


```shell
# Clone this repo to your local workspace
git clone --recurse-submodules https://github.com/oz1ktx/OpenCOMAL.git
# make a build directory
cd OpenCOMAL
mkdir build
# build the code
cd build
cmake ..
make -j
# if you want to install OpenCOMAL or distribute it, make a package
cd ..
cmake -S . -B build -DCPACK_GENERATOR="DEB;RPM"
cmake --build build --target package
```

If you already cloned the repository without submodules, populate the required third-party sources before configuring CMake:

```shell
git submodule update --init --recursive
```

The Z80 assembly and CP/M-compatible runtime work currently depends on these vendored upstream projects under `third_party/`:

- `redcode/Z80`
- `redcode/Zeta`
- `z00m128/sjasmplus`

OpenCOMAL builds them from source as git submodules and keeps them behind the project backend/adapter layer.

### Building on macOS (Apple Silicon)

OpenCOMAL builds natively on arm64 macOS with Apple Clang and Homebrew.

```shell
# 1. Dependencies (bison/flex are needed because macOS ships Bison 2.3)
brew install cmake bison flex qt@6 qscintilla2 nlohmann-json fluidsynth readline

# 2. Submodules
git submodule update --init --recursive

# 3. Environment: Homebrew's bison/flex/readline are keg-only
export PATH=/opt/homebrew/opt/bison/bin:/opt/homebrew/opt/flex/bin:$PATH
export PKG_CONFIG_PATH=/opt/homebrew/lib/pkgconfig:/opt/homebrew/opt/readline/lib/pkgconfig
```

**Interpreter, LSP and tests only (no IDE)**

```shell
cmake -S . -B build -DCOMAL_BUILD_IDE=OFF -DCMAKE_PREFIX_PATH="$(brew --prefix qt@6)"
cmake --build build -j8
ctest --test-dir build
```

**Full build with the Qt IDE**

The IDE needs `qtermwidget6`, which Homebrew does not provide. Build it from source into a local prefix (adjust `PREFIX` as you like; the IDE links to the installed `.dylib`, so keep this folder):

```shell
PREFIX=$HOME/opencomal-deps
QT=$(brew --prefix qt@6)
git clone --depth 1 https://github.com/lxqt/lxqt-build-tools.git
git clone --depth 1 https://github.com/lxqt/qtermwidget.git

cmake -S lxqt-build-tools -B lxqt-build-tools/build -DCMAKE_INSTALL_PREFIX=$PREFIX -DCMAKE_PREFIX_PATH=$QT
cmake --build lxqt-build-tools/build -j8 && cmake --install lxqt-build-tools/build

cmake -S qtermwidget -B qtermwidget/build -DCMAKE_INSTALL_PREFIX=$PREFIX \
      -DCMAKE_PREFIX_PATH="$QT;$PREFIX" -DBUILD_EXAMPLE=OFF
cmake --build qtermwidget/build -j8 && cmake --install qtermwidget/build

# Then, from the OpenCOMAL checkout:
cmake -S . -B build -DCOMAL_BUILD_IDE=ON \
      -DCMAKE_PREFIX_PATH="$QT;$(brew --prefix qscintilla2);$PREFIX"
cmake --build build -j8
./build/comal-ide/comal-ide
```

Notes:

- If you have MacPorts or another `pkg-config` earlier on your `PATH`, keep the `PKG_CONFIG_PATH` above so FluidSynth (and its `readline` dependency) is found.
- macOS packaging (`.app` bundle / `macdeployqt`) is not set up yet; the CPack configuration only produces DEB and RPM packages.
