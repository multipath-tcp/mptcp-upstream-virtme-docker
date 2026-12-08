# SPDX-License-Identifier: GPL-2.0
FROM ubuntu:26.10

LABEL name=mptcp-upstream-virtme-docker

# dependencies for the script
RUN apt-get update && \
	DEBIAN_FRONTEND=noninteractive \
	apt-get dist-upgrade -y && \
	DEBIAN_FRONTEND=noninteractive \
	apt-get install -y --no-install-recommends \
		build-essential libncurses5-dev gcc libssl-dev bc bison byacc automake cmake \
		libelf-dev flex git curl tar hashalot qemu-system-x86 sudo expect \
		python3 python3-pip python3-pkg-resources file virtiofsd \
		busybox-static coreutils python3-requests libvirt-clients udev \
		iputils-ping ethtool klibc-utils kbd rsync ccache netcat-openbsd \
		ca-certificates gnupg2 net-tools kmod \
		libdbus-1-dev libnl-genl-3-dev libibverbs-dev \
		tcpdump \
		pkgconf libmnl-dev libxtables-dev libatm1-dev libbsd-dev libbpf-dev gcc-multilib libcap-dev libdb-dev libnsl-dev libselinux1-dev zlib1g-dev \
		clang clangd clang-tidy lld llvm llvm-dev libcap-dev \
		gdb gdb-multiarch crash dwarves strace trace-cmd linux-perf \
		iptables ebtables nftables bridge-utils socat \
		vim psmisc bash-completion less jq xxd moreutils time bsdextrautils htop \
		gettext-base libevent-dev libtraceevent-dev libnewt0.52 libslang2 libutempter0 python3-newt tmux gawk \
		libdwarf-dev libbfd-dev libnuma-dev libzstd-dev libunwind-dev libdw-dev libslang2-dev python3-dev python3-setuptools binutils-dev libiberty-dev libbabeltrace-dev systemtap-sdt-dev libperl-dev python3-docutils \
		libtap-formatter-junit-perl lcov libjson-xs-perl \
		zstd pigz pbzip2 xz-utils \
		wget lftp cpio u-boot-tools \
		cscope \
		bpftrace \
		golang \
		mptcpize iperf3 netperf pv \
		bmon ifstat pcp pcp-dstat \
		stress-ng \
		python3-jsonschema python3-pexpect python3-scipy \
		nvme-cli fio keyutils ktls-utils libnss-myhostname \
		nbd-client nbd-server \
		netsniff-ng \
		&& \
	apt-get clean

# packetdrill
ARG PACKETDRILL_GIT_URL="https://github.com/multipath-tcp/packetdrill.git"
ARG PACKETDRILL_GIT_BRANCH="mptcp-net-next"
ENV PACKETDRILL_GIT_BRANCH="${PACKETDRILL_GIT_BRANCH}"
RUN cd /opt && \
	git clone "${PACKETDRILL_GIT_URL}" && \
	cd packetdrill && \
		git checkout "${PACKETDRILL_GIT_BRANCH}" && \
		cd gtests/net/packetdrill/ && \
			./configure && \
			make -j"$(nproc)" -l"$(nproc)" && \
			ln -s /opt/packetdrill/gtests/net/packetdrill/packetdrill \
			      /opt/packetdrill/gtests/net/packetdrill/run_all.py \
				/usr/sbin/

# Sparse
ARG SPARSE_GIT_URL="https://kernel.googlesource.com/pub/scm/devel/sparse/sparse.git"
ARG SPARSE_GIT_SHA="37156835e3d725b6d750f000be33ba3814bb2310" # include a fix for __builtin_strlen
RUN cd /opt && \
	git clone "${SPARSE_GIT_URL}" sparse && \
	cd "sparse" && \
		git checkout "${SPARSE_GIT_SHA}" && \
		make -j"$(nproc)" -l"$(nproc)" && \
		make PREFIX=/usr install && \
		cd .. && \
	rm -rf "sparse"

# Pahole
ARG PAHOLE_GIT_URL="https://kernel.googlesource.com/pub/scm/devel/pahole/pahole.git"
ARG PAHOLE_GIT_SHA="v1.32" # include a fix for discarded-qualifiers
RUN cd /opt && \
	git clone "${PAHOLE_GIT_URL}" pahole && \
	cd "pahole" && \
		git checkout "${PAHOLE_GIT_SHA}" && \
		git submodule update --init --recursive && \
		mkdir build && \
		cd build && \
		cmake .. && \
		make -j"$(nproc)" -l"$(nproc)" && \
		make install && \
		ldconfig && \
		cd .. && \
	rm -rf "pahole"

# iproute
ARG IPROUTE2_GIT_URL="https://kernel.googlesource.com/pub/scm/network/iproute2/iproute2.git"
ARG IPROUTE2_GIT_SHA="v7.3.0"
RUN cd /opt && \
	git clone "${IPROUTE2_GIT_URL}" iproute2 && \
	cd iproute2 && \
		git checkout "${IPROUTE2_GIT_SHA}" && \
		./configure --color=auto && \
		make -j"$(nproc)" -l"$(nproc)" && \
		make install && \
		cd .. && \
	rm -rf iproute2

# Jsonnet, to generate perf tests: the Go version is a lot faster than the C++ one
ARG GO_JSONNET_VERSION="v0.21.0"
RUN GOBIN=/usr/local/bin go install "github.com/google/go-jsonnet/cmd/jsonnet@${GO_JSONNET_VERSION}" && \
	rm -rf /root/go /root/.cache/go-build

# Virtme NG
ARG VIRTME_NG_VERSION="1.42"
RUN pip3 install --no-cache-dir --break-system-packages \
	virtme-ng=="${VIRTME_NG_VERSION}"

# to quickly shutdown the VM and more
RUN for i in /usr/lib/klibc/bin/*; do \
	type "$(basename "${i}")" >/dev/null 2>&1 || ln -sv "${i}" /usr/sbin/; \
    done

# CCache for quicker builds with default colours
# Note: use 'ccache -M xG' to increase max size, default is 5GB
ENV PATH=/usr/lib/ccache:/opt/virtme-ng:${PATH}
ENV CCACHE_COMPRESS=true
ENV KBUILD_BUILD_TIMESTAMP="0"
ENV GCC_COLORS=error=01;31:warning=01;35:note=01;36:caret=01;32:locus=01:quote=01

COPY entrypoint.sh *.py /
COPY ./perf/* /perf/

ENTRYPOINT ["/entrypoint.sh"]
