# SPDX-License-Identifier: GPL-2.0-only
# Copyright (C) 2022-present Team LibreELEC (https://libreelec.tv)

PKG_NAME="mold"
PKG_VERSION="3.2.0"
PKG_SHA256="8e1e64313d2fbb1f300de9e44ff5ca0dacf5891b31b052354008c454f458c8c2"
PKG_LICENSE="MIT"
PKG_SITE="https://github.com/rui314/mold"
PKG_URL="https://github.com/rui314/mold/archive/refs/tags/v${PKG_VERSION}.tar.gz"
PKG_DEPENDS_HOST="ccache:host mimalloc:host"
PKG_LONGDESC="mold is a faster drop-in replacement for existing Unix linkers"
PKG_TOOLCHAIN="manual"

# the prebuilt mold:host published as mold-reusable, one for all targets
if listcontains "${BUILD_REUSABLE}" "(all|mold:host)"; then
  reusable_names mold mimalloc
  PKG_DEPENDS_HOST+=" patchelf:host"
elif reusable_host_tool mold mimalloc; then
  PKG_DEPENDS_HOST="mold-reusable:host"
fi

# gcc:host depends on mold:host when MOLD_SUPPORT=yes, and rust:host, cargo:host
# and cargo-reusable:host depend on the toolchain. So only unpack a prebuilt
# rust: the cargo-reusable archive when rust uses it, else the rust snapshots.
if [ "${PKG_REUSABLE}" = "yes" ]; then
  PKG_DEPENDS_UNPACK=""
elif [ "$(get_pkg_variable rust PKG_REUSABLE)" = "yes" ]; then
  # the reusable cargo links against libssl
  PKG_DEPENDS_HOST+=" openssl:host"
  PKG_DEPENDS_UNPACK="cargo-reusable"
else
  PKG_DEPENDS_UNPACK="rustc-snapshot rust-std-snapshot cargo-snapshot"
fi

pre_configure_host() {
  if listcontains "${PKG_DEPENDS_UNPACK}" "cargo-reusable"; then
    PKG_RUST_DIR="$(get_build_dir cargo-reusable)"
  else
    PKG_RUST_DIR="${PKG_BUILD}/rust-snapshot"
    "$(get_build_dir rustc-snapshot)/install.sh" --prefix="${PKG_RUST_DIR}" --disable-ldconfig
    "$(get_build_dir rust-std-snapshot)/install.sh" --prefix="${PKG_RUST_DIR}" --disable-ldconfig
    "$(get_build_dir cargo-snapshot)/install.sh" --prefix="${PKG_RUST_DIR}" --disable-ldconfig
  fi
}

configure_host() {
  cd ${PKG_BUILD}
}

make_host() {
  cd ${PKG_BUILD}

  # rust:host wipes its build dir (and the shared cargo_home) when it unpacks
  export CARGO_HOME="${PKG_BUILD}/cargo_home"
  export RUSTC="${PKG_RUST_DIR}/bin/rustc"
  local rust_host_env="${RUST_HOST//-/_}"
  export "CARGO_TARGET_${rust_host_env^^}_LINKER=${CC}"

  # only link for the target arch, mold defaults to all of them
  local mold_feature
  case "${TARGET_ARCH}" in
    aarch64) mold_feature="arm64" ;;
    arm) mold_feature="arm32" ;;
    *) mold_feature="${TARGET_ARCH}" ;;
  esac

  if listcontains "${BUILD_REUSABLE}" "(all|mold:host)"; then
    mold_feature="arm32,arm64,riscv64,x86_64"
  fi

  ${PKG_RUST_DIR}/bin/cargo rustc -v --release --locked \
                                  --package mold \
                                  --bin mold \
                                  --no-default-features \
                                  --features ${mold_feature},system-allocator \
                                  --config "target.${RUST_HOST}.mimalloc.rustc-link-lib=[]" \
                                  -- \
                                  -L native=${TOOLCHAIN}/lib \
                                  -l mimalloc \
                                  -C link-arg=-Wl,-rpath,${TOOLCHAIN}/lib
}

makeinstall_host() {
  mkdir -p ${TOOLCHAIN}/${TARGET_NAME}/bin
    cp -a ${PKG_BUILD}/.${RUST_HOST}/target/release/mold ${TOOLCHAIN}/${TARGET_NAME}/bin/
    ln -sf mold ${TOOLCHAIN}/${TARGET_NAME}/bin/ld.mold
}

post_makeinstall_host() {
  ln -sf ${TOOLCHAIN}/${TARGET_NAME}/bin/mold ${TARGET_PREFIX}ld.mold

  if listcontains "${BUILD_REUSABLE}" "(all|mold:host)"; then
    save_mold_reusable
  fi
}

# pack mold:host as the mold-reusable archive, with the mimalloc it links.
# target/bin stands in for ${TARGET_NAME}/bin, so that the rpath fits both.
save_mold_reusable() {
  local dir="${PKG_BUILD}/.reusable/mold-reusable-${PKG_REUSABLE_VERSION}"

  rm -rf "${dir}"
  mkdir -p "${dir}/target/bin"
    cp -a ${TOOLCHAIN}/${TARGET_NAME}/bin/{mold,ld.mold} "${dir}/target/bin"
  mkdir -p "${dir}/lib"
    cp -a ${TOOLCHAIN}/lib/libmimalloc.so.* "${dir}/lib"

  reusable_strip_host_debug "${dir}"
  reusable_save "${dir}"
}
