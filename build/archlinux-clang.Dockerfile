FROM archlinux:base

# Set up the compiler. base-devel is kept for make and for the GCC libstdc++ headers that
# Clang compiles against, the same way the other images keep their system compiler. It
# also covers most of what vcpkg needs: autoconf, automake, libtool, bison, flex, pkgconf.
RUN pacman -Syu --noconfirm --needed base-devel cmake git ninja && pacman -Scc --noconfirm && rm -rf /var/cache/pacman/pkg/* /var/lib/pacman/sync/*

# Set up vcpkg
RUN pacman -Syu --noconfirm --needed curl zip unzip tar autoconf-archive python perl rpm-tools dpkg && pacman -Scc --noconfirm && rm -rf /var/cache/pacman/pkg/* /var/lib/pacman/sync/*

# Prepare vcpkg. OpenSpace uses the "builtin" registry, which requires its baseline commit
# to be part of the history of this checkout, so this has to be a full clone. Instead of
# rebuilding the image, the checkout is updated by entrypoint.sh whenever a container starts
RUN git clone -q https://github.com/microsoft/vcpkg /vcpkg && \
    /vcpkg/bootstrap-vcpkg.sh -disableMetrics
ENV VCPKG_ROOT=/vcpkg
ENV PATH="${VCPKG_ROOT}:${PATH}"
ENV VCPKG_DISABLE_METRICS=1

# Set up Clang. Arch is a rolling release, so this tracks whatever Clang is current at
# build time rather than a pinned version. Unlike the versioned clang21 package, this one
# installs unversioned binaries straight into /usr/bin, so no symlinks are needed, and
# lldb matches the compiler version here rather than pulling a second LLVM alongside it.
RUN pacman -Syu --noconfirm --needed clang lld lldb && pacman -Scc --noconfirm && rm -rf /var/cache/pacman/pkg/* /var/lib/pacman/sync/*

ENV CC=/usr/bin/clang
ENV CXX=/usr/bin/clang++

# Install the remaining OpenSpace dependencies. Arch ships headers in the main package,
# so there are no separate -devel/-dev packages to install here. libcups is in here for CEF,
# whose libcef.so links against libcups.so.2; the other distributions pull that in through
# their desktop stacks, but on Arch nothing else in this list depends on it.
RUN pacman -Syu --noconfirm --needed perl mesa glu libglvnd libxcb xcb-util xcb-util-image xcb-util-keysyms xcb-util-renderutil xcb-util-wm xcb-util-cursor libxrender libxi libxkbcommon libxkbcommon-x11 fontconfig freetype2 wayland wayland-protocols libxxf86vm libxrandr libxfixes libxcomposite libxdamage libxss libxinerama libxcursor libx11 libxext xorgproto vulkan-headers mpv dbus at-spi2-core nss nspr libcups xorg-server-xvfb && pacman -Scc --noconfirm && rm -rf /var/cache/pacman/pkg/* /var/lib/pacman/sync/*

# Install AppImage packaging tools. support/cmake/packaging.cmake locates these via
# find_program() on PATH, and support/cmake/appimage.cmake uses them to build the AppImage
# during `cpack --preset linux-appimage`. linuxdeploy and its Qt plugin only ever publish
# a rolling "continuous" release; appimagetool has real version tags, so the "latest"
# redirect is used for it instead so this doesn't need to be re-pinned.
RUN curl -fL --retry 3 -o /usr/local/bin/linuxdeploy https://github.com/linuxdeploy/linuxdeploy/releases/download/continuous/linuxdeploy-x86_64.AppImage && \
    curl -fL --retry 3 -o /usr/local/bin/linuxdeploy-plugin-qt https://github.com/linuxdeploy/linuxdeploy-plugin-qt/releases/download/continuous/linuxdeploy-plugin-qt-x86_64.AppImage && \
    curl -fL --retry 3 -o /usr/local/bin/appimagetool https://github.com/AppImage/appimagetool/releases/latest/download/appimagetool-x86_64.AppImage && \
    chmod +x /usr/local/bin/linuxdeploy /usr/local/bin/linuxdeploy-plugin-qt /usr/local/bin/appimagetool

# Setting up the environment so that we can quickly build OpenSpace from the container
ENV CMAKE_EXPORT_COMPILE_COMMANDS=1
COPY --chmod=755 data/build.sh /
COPY --chmod=755 data/entrypoint.sh /
WORKDIR "/"
ENTRYPOINT ["/entrypoint.sh"]
CMD ["/bin/bash"]
