FROM registry.fedoraproject.org/fedora:rawhide

RUN dnf -y upgrade --refresh && \
    dnf -y install \
        fedora-packager fedpkg rpm-build rpmdevtools rpmautospec rpmlint \
        dnf5-plugins git gcc gcc-c++ cmake ninja-build patch patchutils \
        ripgrep sudo which && \
    dnf clean all

RUN useradd -m -G wheel,mock dev && \
    echo 'dev ALL=(ALL) NOPASSWD: ALL' > /etc/sudoers.d/dev && \
    chmod 0440 /etc/sudoers.d/dev
USER dev
