# Builds the Linux libraries for x64 and arm64 on an x86_64 machine, against glibc 2.28.
# clang and lld run here; /sysroot/<arch> holds the AlmaLinux 8 headers and libraries of each target.
FROM almalinux:8

RUN dnf -y install dnf-plugins-core epel-release && dnf config-manager --set-enabled powertools && \
	dnf -y install clang lld llvm cmake ninja-build git python3.12 perl nasm pkgconf-pkg-config \
		wayland-devel patchelf cpio file binutils && \
	alternatives --set python3 /usr/bin/python3.12 && dnf clean all

# PipeWire, libdecor and liburing are too old or missing in AlmaLinux 8. SDL loads them at runtime and only needs their
# headers and library names here, so the packages of AlmaLinux 9 do not raise the glibc version.
RUN set -e; for target in x64:x86_64 arm64:aarch64; do \
		root=/sysroot/${target%:*}; arch=${target#*:}; \
		for dir in bin sbin lib lib64; do mkdir -p $root/usr/$dir; ln -s usr/$dir $root/$dir; done; \
		dnf -y --installroot=$root --forcearch=$arch --releasever=8 --setopt=reposdir=/etc/yum.repos.d \
			--setopt=tsflags=noscripts --setopt=install_weak_deps=False install \
			glibc-devel kernel-headers gcc-toolset-14-gcc-c++ zlib-devel \
			alsa-lib-devel pulseaudio-libs-devel jack-audio-connection-kit-devel dbus-devel ibus-devel \
			systemd-devel libusb1-devel fribidi-devel libthai-devel libxkbcommon-devel wayland-devel \
			libX11-devel libXext-devel libXrandr-devel libXcursor-devel libXfixes-devel libXi-devel \
			libXrender-devel libXScrnSaver-devel libXtst-devel \
			libdrm-devel mesa-libgbm-devel mesa-libEGL-devel mesa-libGL-devel libglvnd-devel; \
		mkdir -p /tmp/el9 && cd /tmp/el9; \
		dnf -y download --forcearch=$arch --nogpgcheck --disablerepo='*' \
			--repofrompath=el9-app,https://repo.almalinux.org/almalinux/9/AppStream/$arch/os \
			--repofrompath=el9-crb,https://repo.almalinux.org/almalinux/9/CRB/$arch/os \
			--repofrompath=el9-base,https://repo.almalinux.org/almalinux/9/BaseOS/$arch/os \
			pipewire-devel pipewire-libs libdecor-devel libdecor liburing-devel liburing kernel-headers; \
		for rpm in *.$arch.rpm; do rpm2cpio $rpm | (cd $root && cpio -idmu --quiet); done; \
		cd / && rm -rf /tmp/el9 $root/var/cache/dnf; \
	done; dnf clean all
